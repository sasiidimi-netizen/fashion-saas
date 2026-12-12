import 'package:flutter/services.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'auth.dart';
import 'controls.dart';
import 'home.dart';
import 'i18n.dart';
import 'theme.dart';
import 'upi.dart';

String groupOf(String status) => switch (status) { 'new' => 'new', 'preparing' || 'ready' => 'confirmed', 'on_the_way' => 'shipped', 'delivered' => 'done', 'cancelled' => 'cancelled', 'returned' => 'returned', _ => 'confirmed' };

const _chipCol = {'new': Color(0xFF5E4200), 'confirmed': Color(0xFF047B5D), 'shipped': Color(0xFF00527C), 'done': Color(0xFF047B5D), 'cancelled': Color(0xFF8E0B21), 'returned': Color(0xFF5E4200)};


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
  // The hairline under the tab strip: up while a refresh is replacing orders already on screen.
  bool refreshing = false;
  DateTime? _refreshFrom;
  void _refreshStart() {
    if (all.isEmpty) return; // first paint is the skeleton's job
    _refreshFrom = DateTime.now();
    if (mounted && !refreshing) setState(() => refreshing = true);
  }

  void _refreshEnd() {
    final from = _refreshFrom;
    if (from == null) return;
    final left = 420 - DateTime.now().difference(from).inMilliseconds;
    Future<void>.delayed(Duration(milliseconds: left < 0 ? 0 : left), () {
      if (mounted) setState(() { refreshing = false; _refreshFrom = null; });
    });
  }
  String? err, filter = 'new';
  String? busyId;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    // A tap on the Store action tile can land before this tab is built, so take the filter it
    // asked for here. Without this the value sat unconsumed and the tab opened on Pending.
    final wantGroup = widget.shop.focusGroup.value;
    if (wantGroup != null) { widget.shop.focusGroup.value = null; filter = wantGroup; }
    final oj = widget.shop.api.peek('${widget.shop.base}/lite/orders');
    if (oj is Map) { orders = oj['orders'] as List; more = oj['more'] == true; loading = false; }
    load();
    widget.shop.orderPing.addListener(_ping);
    widget.shop.tick.addListener(_ping);
    widget.shop.focusOrder.addListener(_focus);
    widget.shop.focusGroup.addListener(_focusGroup);
  }

  void _ping() => load(quiet: true);
  void _focus() {
    final id = widget.shop.focusOrder.value;
    if (id == null) return;
    _applyFocus();
    load(quiet: true);
  }

  // Land on the filter that holds the focused order. Runs again after every load so
  // a tap that arrived before the orders were loaded still ends up in the right place.
  void _applyFocus() {
    final id = widget.shop.focusOrder.value;
    if (id == null) return;
    final o = all.where((x) => x['id'] == id);
    if (o.isEmpty) return; // not on the first page yet: keep it for the next load
    final g = groupOf('${o.first['status']}');
    // One jump, then the strip belongs to the seller again. Without this the focused order kept
    // re-pinning the tab after every refresh, which pulled a Confirmed tab back to Pending.
    widget.shop.focusOrder.value = null;
    if (filter != g) setState(() => filter = g);
  }

  void _focusGroup() {
    final g = widget.shop.focusGroup.value;
    if (g == null) return;
    widget.shop.focusGroup.value = null;
    if (filter != g) setState(() => filter = g);
  }

  @override
  void dispose() { widget.shop.orderPing.removeListener(_ping); widget.shop.tick.removeListener(_ping); widget.shop.focusOrder.removeListener(_focus); widget.shop.focusGroup.removeListener(_focusGroup); timer?.cancel(); super.dispose(); }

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
    _refreshStart();
    try {
      final j = await widget.shop.api.call('GET', '${widget.shop.base}/lite/orders') as Map;
      if (!mounted) return;
      final ids = {for (final o in (j['orders'] as List)) (o as Map)['id']};
      setState(() {
        orders = j['orders'] as List; loading = false; err = null;
        older = [for (final o in older) if (!ids.contains((o as Map)['id'])) o];
        if (older.isEmpty) more = j['more'] == true;
      });
      _applyFocus();
      widget.shop.orderBadge.value = ((j['counts'] as Map?)?['new'] as num?)?.toInt() ?? orders.where((o) => o['status'] == 'new').length;
    } catch (e) {
      if (mounted && !quiet) setState(() { loading = false; err = errText(e); });
    } finally {
      _refreshEnd();
    }
  }

  // Choosing is a sheet, the same shape as the category and country pickers: it rises from the
  // bottom, one row per reason, and a swipe away cancels.
  Future<String?> askReason() => showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.white,
        barrierColor: const Color(0x66000000),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(kRadiusSheet))),
        builder: (c) => SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 10),
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text(t('cwhy'), style: const TextStyle(fontSize: Tx.h2, fontWeight: FontWeight.w700, letterSpacing: 0))),
            const SizedBox(height: 10),
            for (final k in ['r1', 'r2', 'r3', 'r4', 'r5'])
              Column(children: [
                const Divider(height: 1, thickness: 1, color: line),
                InkWell(
                  key: Key('reason_$k'),
                  onTap: () => Navigator.pop(c, t(k)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Row(children: [
                      Expanded(child: Text(t(k), style: const TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w600))),
                      const Icon(Icons.arrow_forward_ios, size: 14, color: mut),
                    ]),
                  ),
                ),
              ]),
            const SizedBox(height: 12),
          ]),
        ),
      );

  Future<bool> askYes(String title) => confirmDialog(
        context,
        title: title,
        action: t('yes'),
        cancel: t('back'),
        danger: false,
      );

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
      if (mounted) {
        toast(context, t(switch (kind) {
          'confirm' => 'ok_confirmed',
          'ship' => 'ok_shipped',
          'deliver' => 'ok_delivered',
          'cancel' => 'ok_cancelled',
          'return' => 'ok_returned',
          _ => 'saved',
        }));
      }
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

  Widget timelineRow(Map o) {
    final st = '${o['status']}';
    final pickup = o['method'] != 'delivery';
    final reached = switch (st) { 'new' => 0, 'preparing' || 'ready' => 1, 'on_the_way' => 2, 'delivered' => 3, _ => -1 };
    final labels = [t('tl1'), t('tl2'), pickup ? t('tl3p') : t('tl3'), t('tl4')];
    if (reached < 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(children: [
        for (var k = 0; k < 4; k++) ...[
          Expanded(child: Column(children: [
            Row(children: [
              Expanded(child: Container(height: 2, color: k == 0 ? Colors.transparent : (k <= reached ? ink : line))),
              Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: k <= reached ? ink : Colors.white, border: Border.all(color: k <= reached ? ink : line, width: 2))),
              Expanded(child: Container(height: 2, color: k == 3 ? Colors.transparent : (k < reached ? ink : line))),
            ]),
            const SizedBox(height: 4),
            Text(labels[k], style: TextStyle(fontSize: Tx.micro, color: k <= reached ? ink : mut, fontWeight: k == reached ? FontWeight.w700 : FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
        ],
      ]),
    );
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

  Widget card(Map o) {
    final st = '${o['status']}';
    final g = groupOf(st);
    final busy = busyId == o['id'];
    final items = (o['items'] as List).cast<Map>();
    final isDel = o['method'] == 'delivery';
    final col = _chipCol[g]!;
    final label = switch (g) { 'new' => t('newo'), 'confirmed' => t('confirmed'), 'shipped' => t('shipped'), 'done' => t('done'), 'cancelled' => t('cancelled'), _ => t('returned') };
    final callBtn = Big(t('call'), () => openExternal(context, Uri.parse('tel:${o['customer_phone']}')), color: Colors.white, border: true, icon: Icons.call_outlined, height: 46);
    return Card1(
      hi: widget.shop.focusOrder.value == o['id'],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text('${o['customer_name']}', style: TxStyles.h2)),
          Text(rupees(o['total_paise'] as num), style: TxStyles.h2.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          Container(
            padding: const EdgeInsets.fromLTRB(9, 4, 11, 4),
            decoration: BoxDecoration(color: col.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 6, height: 6, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontSize: Tx.sm, fontWeight: FontWeight.w700, color: col)),
            ]),
          ),
          const SizedBox(width: 8),
          Text('#${o['number']}', style: const TextStyle(fontSize: Tx.sm, color: mut)),
          if (o['confirmed_by'] == 'customer' && g != 'new') ...[const SizedBox(width: 8), const Icon(Icons.verified_outlined, size: 15, color: Color(0xFF047B5D)), const SizedBox(width: 3), Flexible(child: Text(t('confby'), style: const TextStyle(fontSize: Tx.cap, color: Color(0xFF047B5D), fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis))],
        ]),
        const SizedBox(height: 12),
        for (final i in items) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(itemLine(i), style: TxStyles.h3.copyWith(color: Color(0xFF3A3A37), height: 1.3))),
        if (g == 'new') ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFFF6D6), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFF3E1A0))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.hourglass_empty_outlined, size: 18, color: Color(0xFF5E4200)),
              const SizedBox(width: 8),
              Expanded(child: Text(t('unconf'), style: const TextStyle(fontSize: Tx.sm, color: Color(0xFF6B4A00), height: 1.3))),
            ]),
          ),
        ],
        if ((g == 'cancelled' || g == 'returned') && '${o['cancel_reason'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${o['cancelled_by'] == 'customer' ? '${t('cby_c')}: ' : ''}${o['cancel_reason']}', style: const TextStyle(fontSize: Tx.body, color: Color(0xFF8E0B21), fontWeight: FontWeight.w700))),
        const SizedBox(height: 4),
        // A label, not a link: it reads as the section heading for the address below, so it uses the
        // same quiet grey as every other label and adds no fifth hue to the card.
        Text(isDel ? '${t('delivery')}${(o['zone_name'] ?? '') != '' ? ', ${o['zone_name']}' : ''}' : t('pickup'), style: const TextStyle(color: mut, fontSize: Tx.body, fontWeight: FontWeight.w600)),
        if (isDel && '${o['address'] ?? ''}'.isNotEmpty) Text('${o['address']}', style: const TextStyle(color: mut, fontSize: Tx.body)),
        if ('${o['note'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${t('note')}: ${o['note']}', style: const TextStyle(color: mut, fontSize: Tx.body))),
        const SizedBox(height: 16),
        Container(height: 1, color: line),
        const SizedBox(height: 12),
        // The buyer pays by scanning a UPI code; the seller confirms it. Sits above the status
        // actions because collecting money comes before moving the order along.
        if (g == 'new' || g == 'confirmed') ...[
          Big('Pay by UPI', () => openPayByUpi(context, o), color: Colors.white, border: true, icon: Icons.qr_code_2, height: 46, oneLine: true),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        if (g == 'new') ...[
          IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: Big(t('askconf'), () => askConfirm(o), color: Colors.white, border: true, icon: Icons.chat_outlined, height: 46, oneLine: true)), const SizedBox(width: 8), Expanded(child: callBtn)])),
          const SizedBox(height: 12),
          Big(t('confirm'), () => step(o, 'confirm'), busy: busy),
        ] else if (g == 'confirmed') ...[
          IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: Big(t('sendupd'), () => sendUpdate(o), color: Colors.white, border: true, icon: Icons.chat_outlined, height: 46, oneLine: true)), const SizedBox(width: 8), Expanded(child: callBtn)])),
          const SizedBox(height: 12),
          Big(isDel ? t('markship') : t('markdone'), () => step(o, isDel ? 'ship' : 'deliver'), busy: busy),
        ] else if (g == 'shipped') ...[
          IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: Big(t('sendupd'), () => sendUpdate(o), color: Colors.white, border: true, icon: Icons.chat_outlined, height: 46, oneLine: true)), const SizedBox(width: 8), Expanded(child: callBtn)])),
          const SizedBox(height: 12),
          Big(t('markdone'), () => step(o, 'deliver'), busy: busy),
          Center(child: TextButton(onPressed: busy ? null : () => step(o, 'return'), child: Text(t('markret'), style: const TextStyle(color: Color(0xFF5E4200), fontSize: Tx.body)))),
        ] else if (g == 'done' || g == 'returned') ...[
          IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: Big(t('sendupd'), () => sendUpdate(o), color: Colors.white, border: true, icon: Icons.chat_outlined, height: 46, oneLine: true)), const SizedBox(width: 8), Expanded(child: callBtn)])),
        ] else
          callBtn,
        if (g == 'new' || g == 'confirmed' || g == 'shipped')
          // 40 dp of text, 48 dp of touch: Material's padded target reaches past the drawn
          // label without changing it, so the row keeps its height and the finger gets the space.
          Center(child: TextButton(style: TextButton.styleFrom(tapTargetSize: MaterialTapTargetSize.padded, minimumSize: const Size(0, 44)), onPressed: busy ? null : () => step(o, 'cancel'), child: Text(t('cancel'), style: const TextStyle(color: Color(0xFF8E0B21), fontSize: Tx.body)))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = all.where((o) => filter == 'all' || groupOf('${o['status']}') == filter).toList();
    final fo = widget.shop.focusOrder.value;
    shown.sort((a, b) => (b['id'] == fo ? 1 : 0).compareTo(a['id'] == fo ? 1 : 0));
    return Column(children: [
      ValueListenableBuilder<String>(valueListenable: lang, builder: (_, v, _) => TabHead(t('orders'), lang: v, onLang: (c) => setLang(widget.shop.api, c))),
      TabStrip(
        tabs: [
          TabItem('all', t('all')),
          TabItem('new', t('newo')),
          TabItem('confirmed', t('confirmed')),
          TabItem('shipped', t('shipped')),
          TabItem('done', t('done')),
          TabItem('cancelled', t('cancelled')),
          TabItem('returned', t('returned')),
        ],
        selected: filter ?? 'new',
        onSelect: (id) => setState(() => filter = id),
        keyPrefix: 'ordertab',
      ),
      RefreshingBar(on: refreshing),
      const SizedBox(height: 12),
      Expanded(
        child: loading
            ? const SkeletonList()
            : err != null
                ? Center(child: ErrorState(label: t('retry'), onRetry: load))
                : RefreshIndicator(
                    color: ink,
                    onRefresh: withTap(load),
                    child: shown.isEmpty
                        ? ListView(children: [
                            // Centre the empty state in the list area rather than parking it
                            // under the tabs, so an empty tab reads as empty, not as unloaded.
                            SizedBox(
                              height: 360,
                              child: Empty(Icons.search_off_outlined, t('empty_${filter}_t'), t('empty_${filter}_s')),
                            ),
                            if (more) Padding(padding: const EdgeInsets.all(20), child: OutlinedButton(onPressed: loadingOlder ? null : loadOlder, child: Text(loadingOlder ? 'Loading...' : 'Show older orders'))),
                          ])
                        : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 100), children: [
                            for (var i = 0; i < shown.length; i++) RepaintBoundary(child: Appear(index: i, child: card(shown[i] as Map))),
                            if (more) Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton(onPressed: loadingOlder ? null : loadOlder, child: Text(loadingOlder ? 'Loading...' : 'Show older orders'))),
                          ]),
                  ),
      ),
    ]);
  }
}

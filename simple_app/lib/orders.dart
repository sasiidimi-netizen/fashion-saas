import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'auth.dart';
import 'home.dart';
import 'i18n.dart';
import 'theme.dart';

String groupOf(String status) => status == 'new' ? 'new' : status == 'delivered' ? 'done' : status == 'cancelled' ? 'cancelled' : 'confirmed';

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
  bool loading = true;
  String? err, filter = 'new';
  String? busyId;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    load();
    widget.shop.orderPing.addListener(_ping);
    timer = Timer.periodic(const Duration(seconds: 60), (_) => load(quiet: true));
  }

  void _ping() => load(quiet: true);

  @override
  void dispose() { widget.shop.orderPing.removeListener(_ping); timer?.cancel(); super.dispose(); }

  Future<void> load({bool quiet = false}) async {
    try {
      final j = await widget.shop.api.call('GET', '${widget.shop.base}/lite/orders') as Map;
      if (!mounted) return;
      setState(() { orders = j['orders'] as List; loading = false; err = null; });
      widget.shop.orderBadge.value = orders.where((o) => o['status'] == 'new').length;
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

  Future<void> step(Map o, String kind) async {
    String? reason;
    if (kind == 'cancel') {
      reason = await askReason();
      if (reason == null || !mounted) return;
    }
    setState(() => busyId = o['id'] as String);
    try {
      final path = switch ((kind, o['status'])) {
        ('confirm', _) => ['preparing'],
        ('cancel', _) => ['cancelled'],
        ('done', 'preparing') => ['ready', 'delivered'],
        _ => ['delivered'],
      };
      for (final s in path) {
        await widget.shop.api.call('POST', '${widget.shop.base}/lite/orders/${o['id']}/status', {'status': s, if (s == 'cancelled' && reason != null) 'reason': reason});
      }
      await load();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => busyId = null);
  }

  Future<void> wa(Map o) async {
    final p = '${o['customer_phone']}'.replaceAll(RegExp(r'\D'), '');
    final ten = p.length > 10 ? p.substring(p.length - 10) : p;
    final lines = [for (final i in (o['items'] as List)) itemLine(i as Map)].join(', ');
    final msg = 'Hello ${o['customer_name']}, this is about your order #${o['number']} ($lines). ';
    await launchUrl(Uri.parse('https://wa.me/91$ten?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  /// Asks the customer to reply, so the owner has a real signal before verifying.
  Future<void> askConfirm(Map o) async {
    final p = '${o['customer_phone']}'.replaceAll(RegExp(r'\D'), '');
    final ten = p.length > 10 ? p.substring(p.length - 10) : p;
    final lines = [for (final i in (o['items'] as List)) itemLine(i as Map)].join(', ');
    final link = '${o['confirm_url'] ?? ''}';
    final msg = 'Hello ${o['customer_name']}, we received your order #${o['number']} ($lines). Please tap this link to confirm it:\n$link';
    await launchUrl(Uri.parse('https://wa.me/91$ten?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  Widget card(Map o) {
    final st = '${o['status']}';
    final g = groupOf(st);
    final busy = busyId == o['id'];
    final items = (o['items'] as List).cast<Map>();
    final isDel = o['method'] == 'delivery';
    return Card1(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text('${o['customer_name']}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
          Text(rupees(o['total_paise'] as num), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        for (final i in items) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(itemLine(i), style: const TextStyle(fontSize: 16))),
        if (g == 'new') ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFFFF3CD), borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.hourglass_empty_rounded, size: 18, color: Color(0xFF664D03)),
              const SizedBox(width: 8),
              Expanded(child: Text('${t('unconfb')}. ${t('unconf')}', style: const TextStyle(fontSize: 14, color: Color(0xFF664D03)))),
            ]),
          ),
        ],
        if (g == 'confirmed') ...[
          const SizedBox(height: 8),
          Row(children: [const Icon(Icons.verified_rounded, size: 18, color: Color(0xFF1B7F3B)), const SizedBox(width: 6), Text(o['confirmed_by'] == 'customer' ? t('confby') : t('verb'), style: const TextStyle(fontSize: 14, color: Color(0xFF1B7F3B), fontWeight: FontWeight.w700))]),
        ],
        if (g == 'cancelled' && '${o['cancel_reason'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${o['cancelled_by'] == 'customer' ? '${t('cby_c')}: ' : ''}${o['cancel_reason']}', style: const TextStyle(fontSize: 14, color: Color(0xFFB3261E), fontWeight: FontWeight.w700))),
        const SizedBox(height: 6),
        Text(isDel ? '${t('delivery')}${(o['zone_name'] ?? '') != '' ? ', ${o['zone_name']}' : ''}' : t('pickup'), style: const TextStyle(color: mut, fontSize: 15)),
        if (isDel && '${o['address'] ?? ''}'.isNotEmpty) Text('${o['address']}', style: const TextStyle(color: mut, fontSize: 15)),
        if ('${o['note'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${t('note')}: ${o['note']}', style: const TextStyle(color: mut, fontSize: 15))),
        const SizedBox(height: 12),
        if (g == 'new') ...[
          Big(t('askconf'), () => askConfirm(o), color: Colors.white, border: true, icon: Icons.chat_outlined),
          const SizedBox(height: 8),
          Big(t('call'), () => launchUrl(Uri.parse('tel:${o['customer_phone']}')), color: Colors.white, border: true, icon: Icons.call_outlined),
        ] else
        IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: Big(g == 'new' ? t('askconf') : t('whatsapp'), () => g == 'new' ? askConfirm(o) : wa(o), color: Colors.white, border: true, icon: Icons.chat_outlined)),
          const SizedBox(width: 10),
          Expanded(child: Big(t('call'), () => launchUrl(Uri.parse('tel:${o['customer_phone']}')), color: Colors.white, border: true, icon: Icons.call_outlined)),
        ])),
        if (g == 'new' || g == 'confirmed') ...[
          const SizedBox(height: 10),
          Big(g == 'new' ? t('confirm') : t('markdone'), () => step(o, g == 'new' ? 'confirm' : 'done'), busy: busy),
          Center(child: TextButton(onPressed: busy ? null : () => step(o, 'cancel'), child: Text(t('cancel'), style: const TextStyle(color: Color(0xFFB3261E), fontSize: 15)))),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    int n(String g) => orders.where((o) => groupOf('${o['status']}') == g).length;
    final shown = orders.where((o) => groupOf('${o['status']}') == filter).toList();
    Widget chip(String g, String label) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text('$label (${n(g)})', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: filter == g ? Colors.white : ink)),
            selected: filter == g,
            showCheckmark: false,
            selectedColor: ink,
            backgroundColor: Colors.white,
            side: const BorderSide(color: line),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            onSelected: (_) => setState(() => filter = g),
          ),
        );
    return Column(children: [
      ValueListenableBuilder<String>(valueListenable: lang, builder: (_, v, _) => TabHead(t('orders'), lang: v, onLang: (c) => setLang(widget.shop.api, c))),
      SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20), child: Row(children: [chip('new', t('newo')), chip('confirmed', t('confirmed')), chip('done', t('done')), chip('cancelled', t('cancelled'))])),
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
                        ? ListView(children: [Padding(padding: const EdgeInsets.all(40), child: Text(t('noorders'), textAlign: TextAlign.center, style: const TextStyle(color: mut, fontSize: 16)))])
                        : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [for (final o in shown) card(o as Map)]),
                  ),
      ),
    ]);
  }
}

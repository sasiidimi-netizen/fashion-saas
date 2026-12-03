import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';
import 'products.dart';
import 'orders.dart';
import 'notifications.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

class HomeTab extends StatefulWidget {
  const HomeTab(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<HomeTab> createState() => _HomeState();
}

class _HomeState extends State<HomeTab> {
  String range = 'today';
  DateTimeRange? custom;
  Map? data;
  String? err;
  bool loading = true;
  int unread = 0;
  Ctx get c => widget.ctx;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final qs = range == 'custom' && custom != null
          ? 'range=custom&from=${custom!.start.toIso8601String().substring(0, 10)}&to=${custom!.end.toIso8601String().substring(0, 10)}'
          : 'range=$range';
      final r = await c.api.call('GET', '${c.base}/dashboard?$qs');
      int u = 0;
      try { final n = await c.api.call('GET', '${c.base}/notifications'); u = ((n['notifications'] as List?) ?? []).where((x) => x['read_at'] == null).length; } catch (_) {}
      if (mounted) setState(() { data = r; err = null; loading = false; unread = u; });
    } catch (e) {
      if (mounted) setState(() { err = friendly(e); loading = false; });
    }
  }

  String greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
  }

  String dateLine() {
    const d = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const m = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    final n = DateTime.now();
    return '${d[n.weekday - 1]}, ${n.day} ${m[n.month - 1]}';
  }

  Future<void> pickCustom() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: now,
        initialDateRange: custom ?? DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
        helpText: 'Custom range', saveText: 'Apply');
    if (r == null) return;
    setState(() { range = 'custom'; custom = r; loading = true; });
    load();
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    return Scaffold(
      body: SafeArea(child: RefreshIndicator(color: T.primary, onRefresh: () async { await c.reload(); await load(); }, child: ListView(
        padding: const EdgeInsets.fromLTRB(T.inset, T.s12, T.inset, T.s24),
        children: [
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${c.store['name']}', style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Pill(c.published ? 'Live' : (c.paused ? 'Paused' : 'Draft'), tone: c.published ? Tone.success : Tone.warning, icon: c.published ? Icons.circle : (c.paused ? Icons.pause_circle_outline_rounded : Icons.edit_outlined)),
            ])),
            IconButton(
              tooltip: 'Notifications',
              onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationsScreen(c))); load(); },
              icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_outlined)),
            ),
            PopupMenuButton<String>(
              tooltip: 'Account', offset: const Offset(0, 48), color: T.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rInput)),
              onSelected: (v) { if (v == 'out') c.logout(); },
              itemBuilder: (_) => const [PopupMenuItem(value: 'out', child: Text('Log out'))],
              child: Container(width: 40, height: 40, alignment: Alignment.center, decoration: const BoxDecoration(color: T.tint, shape: BoxShape.circle),
                  child: Text(('${c.store['name']}'.trim().isEmpty ? 'S' : '${c.store['name']}'.trim()[0]).toUpperCase(), style: T.bodyStrong.copyWith(color: T.primary))),
            ),
          ]),
          const SizedBox(height: T.s20),
          Text('${greeting()}', style: T.title),
          const SizedBox(height: 2),
          Text(dateLine(), style: T.bodySmall),
          const SizedBox(height: T.s16),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            for (final r in const [['today', 'Today'], ['7d', '7 days'], ['30d', '30 days']]) Padding(padding: const EdgeInsets.only(right: T.s8), child: ChoiceChip(
              label: Text(r[1]), selected: range == r[0], onSelected: (_) { setState(() { range = r[0]; loading = true; }); load(); })),
            Padding(padding: const EdgeInsets.only(right: T.s8), child: ChoiceChip(
              label: Text(range == 'custom' && custom != null ? '${custom!.start.day}/${custom!.start.month} - ${custom!.end.day}/${custom!.end.month}' : 'Custom'),
              selected: range == 'custom', onSelected: (_) => pickCustom())),
          ])),
          const SizedBox(height: T.s16),
          if (loading && d == null) const Column(children: [Row(children: [Expanded(child: Skeleton(h: 92, r: 14)), SizedBox(width: 12), Expanded(child: Skeleton(h: 92, r: 14))]), SizedBox(height: 16), Skeleton(h: 120, r: 14)])
          else if (err != null && d == null) SizedBox(height: 320, child: ErrorState(err!, onRetry: () { setState(() => loading = true); load(); }))
          else if (d != null) ..._content(d),
        ],
      ))),
    );
  }

  List<Widget> _content(Map d) {
    final m = d['metrics'] as Map, a = d['action'] as Map, recent = d['recent_orders'] as List, setup = d['setup'] as Map;
    final low = a['low_stock'] as List;
    final newOrders = a['new_orders'] as int, failed = a['failed_payments'] as int;
    final nothing = (m['orders'] as int) == 0 && recent.isEmpty;
    final actions = <Widget>[
      if (newOrders > 0) _action(Icons.fiber_new_rounded, Tone.info, '$newOrders new ${newOrders == 1 ? 'order' : 'orders'}', 'Confirm or cancel', () => c.goTab(1, ordersFilter: 'new')),
      if (failed > 0) _action(Icons.error_outline_rounded, Tone.error, '$failed failed ${failed == 1 ? 'payment' : 'payments'}', 'In the last 7 days', () => c.goTab(1, ordersFilter: 'all')),
      for (final l in low.take(3)) _action(Icons.inventory_2_outlined, Tone.warning, '${l['title']}', '${[l['size'], l['colour']].where((x) => '$x'.isNotEmpty).join(' / ')}: ${(l['available'] as int) <= 0 ? 'out of stock' : '${l['available']} left'}',
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductScreen(c, l['product_id'])))),
      if (!(setup['published'] as bool) || (setup['active_products'] as int) == 0)
        _action(Icons.rocket_launch_outlined, Tone.primary, (setup['active_products'] as int) == 0 ? 'Add your first product' : 'Publish your store', (setup['active_products'] as int) == 0 ? 'Customers need something to buy' : 'Your store is still a draft', () => c.goTab((setup['active_products'] as int) == 0 ? 2 : 3)),
    ];
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: MetricTile(label: 'Net sales', value: rupees(m['net_paise'] as int), hint: (m['refunds_paise'] as int) > 0 ? 'After ${rupees(m['refunds_paise'] as int)} refunds' : null,
            info: 'Money actually captured: paid online orders, plus cash-on-delivery orders once delivered, minus refunds. Unpaid and cancelled orders are not counted.')),
        const SizedBox(width: T.s12),
        Expanded(child: MetricTile(label: 'Orders', value: '${m['orders']}', info: 'Orders placed in this period, not counting cancelled ones.')),
      ]),
      if ((d['top_products'] as List? ?? []).isNotEmpty) ...[const SectionTitle('Top products'),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (var i = 0; i < (d['top_products'] as List).length; i++) ...[
            if (i > 0) const Divider(),
            Builder(builder: (_) { final t = (d['top_products'] as List)[i] as Map; return InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductScreen(c, t['id']))), child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: T.s16, vertical: T.s8),
              child: Row(children: [
                PhotoThumb(t['image_url'] as String?, size: 44),
                const SizedBox(width: T.s12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t['title']}', style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('${t['units']} sold', style: T.caption),
                ])),
                Text(rupees(int.parse('${t['revenue_paise']}')), style: T.bodyStrong),
              ]))); }),
          ]])),
      ],
      if (actions.isNotEmpty) ...[const SectionTitle('Action needed'), AppCard(padding: EdgeInsets.zero, child: Column(children: [
        for (var i = 0; i < actions.length; i++) ...[if (i > 0) const Divider(), actions[i]]]))],
      const SectionTitle('Quick actions'),
      Row(children: [
        Expanded(child: _quick(Icons.add_rounded, 'Add product', () => c.goTab(2))),
        const SizedBox(width: T.s8),
        Expanded(child: _quick(Icons.open_in_new_rounded, 'View store', () => c.goTab(3))),
        const SizedBox(width: T.s8),
        Expanded(child: _quick(Icons.share_rounded, 'Share store', () async {
          await Clipboard.setData(ClipboardData(text: c.publicUrl));
          await Share.share('Shop at ${c.store['name']}: ${c.publicUrl}', subject: '${c.store['name']}');
        })),
      ]),
      SectionTitle('Recent orders', action: recent.isEmpty ? null : 'See all', onAction: () => c.goTab(1, ordersFilter: 'all')),
      if (nothing) AppCard(child: Row(children: [
        const Icon(Icons.insights_outlined, color: T.muted), const SizedBox(width: T.s12),
        const Expanded(child: Text('Sales and orders will appear here after your first order. Share your store link to get started.', style: T.bodySmall)),
      ]))
      else AppCard(padding: EdgeInsets.zero, child: Column(children: [
        for (var i = 0; i < recent.length; i++) ...[if (i > 0) const Divider(), OrderRow(recent[i] as Map, onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderScreen(c, recent[i]['id'])));
          load();
        })]])),
    ];
  }

  Widget _action(IconData icon, Tone tone, String title, String sub, VoidCallback onTap) => InkWell(onTap: onTap, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: T.s16, vertical: T.s12),
        child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: toneBg(tone), borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 20, color: toneFg(tone))),
          const SizedBox(width: T.s12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis), Text(sub, style: T.caption, maxLines: 1, overflow: TextOverflow.ellipsis)])),
          const Icon(Icons.chevron_right_rounded, color: T.muted),
        ]),
      ));

  Widget _quick(IconData icon, String label, VoidCallback onTap) => AppCard(onTap: onTap, padding: const EdgeInsets.symmetric(vertical: T.s16, horizontal: T.s8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: T.primary), const SizedBox(height: T.s8), Text(label, style: T.caption.copyWith(color: T.text, fontWeight: FontWeight.w500), textAlign: TextAlign.center)]));
}

import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

String _rs(dynamic paise) {
  final p = int.tryParse('$paise') ?? 0;
  final n = p % 100 == 0 ? '${p ~/ 100}' : (p / 100).toStringAsFixed(2);
  return '₹${n.replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+\d(\.|$))'), (m) => '${m[1]},')}';
}

String _d(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// Reports with a plain-language definition behind every number. Traffic and RTO are shown as "not measured" on purpose.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<AnalyticsScreen> createState() => _AnalyticsState();
}

class _AnalyticsState extends State<AnalyticsScreen> {
  int days = 30;
  Map? ov, pr, cu, op;
  String? err;
  Ctx get c => widget.ctx;
  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { ov = null; err = null; });
    final to = DateTime.now(), from = to.subtract(Duration(days: days - 1));
    final qs = '?from=${_d(from)}&to=${_d(to)}';
    try {
      final r = await Future.wait([for (final p in ['overview', 'products', 'customers', 'operations']) c.api.call('GET', '${c.base}/reports/$p$qs')]);
      if (mounted) setState(() { ov = r[0]; pr = r[1]; cu = r[2]; op = r[3]; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Widget _bars(List daily) {
    final mx = daily.fold<int>(1, (m, x) => (int.tryParse('${x['gross']}') ?? 0) > m ? int.parse('${x['gross']}') : m);
    return SizedBox(height: 96, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final x in daily) Expanded(child: Tooltip(message: '${x['day']}: ${_rs(x['gross'])} · ${x['orders']} orders', triggerMode: TooltipTriggerMode.tap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 1.5),
        child: Container(height: 8 + 88 * ((int.tryParse('${x['gross']}') ?? 0) / mx), decoration: BoxDecoration(color: T.primary, borderRadius: BorderRadius.circular(3)))))),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final o = ov;
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics'), bottom: PreferredSize(preferredSize: const Size.fromHeight(56), child: SizedBox(height: 56, child: ListView(
        scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: T.inset, vertical: T.s8),
        children: [for (final x in const [[1, 'Today'], [7, 'Last 7 days'], [30, 'Last 30 days'], [90, 'Last 90 days']]) Padding(padding: const EdgeInsets.only(right: T.s8), child: ChoiceChip(
          label: Text('${x[1]}'), selected: days == x[0], onSelected: (_) { days = x[0] as int; load(); }))])))),
      body: o == null ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
          : RefreshIndicator(color: T.primary, onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
        Builder(builder: (_) {
          final def = o['definitions'] as Map;
          return Column(children: [
            Container(
              width: double.infinity, padding: const EdgeInsets.all(T.s20),
              decoration: BoxDecoration(color: T.ink, borderRadius: BorderRadius.circular(T.rHero)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Expanded(child: Text('NET SALES', style: T.heroOverline)),
                  Tooltip(message: '${def['net_sales']}', triggerMode: TooltipTriggerMode.tap, showDuration: const Duration(seconds: 5),
                      child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFFAFB3AC)))),
                ]),
                const SizedBox(height: T.s8),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(_rs(o['net_sales_paise']), style: T.heroMetric)),
                const SizedBox(height: T.s16),
                Container(height: 3, width: 44, decoration: BoxDecoration(color: T.signal, borderRadius: BorderRadius.circular(2))),
                const SizedBox(height: T.s16),
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Orders', style: T.heroBody), const SizedBox(height: 2),
                    Text('${o['orders']}', style: T.heroMetric.copyWith(fontSize: 20)),
                    Text('${o['cancelled']} cancelled', style: T.heroBody.copyWith(fontSize: 11)),
                  ])),
                  Container(width: 1, height: 36, color: const Color(0x33FFFFFF)),
                  Expanded(child: Padding(padding: const EdgeInsets.only(left: T.s16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Average order', style: T.heroBody), const SizedBox(height: 2),
                    FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(o['average_order_value_paise'] == null ? '-' : _rs(o['average_order_value_paise']), style: T.heroMetric.copyWith(fontSize: 20))),
                  ]))),
                ]),
              ]),
            ),
            const SizedBox(height: T.s12),
            Row(children: [
              Expanded(child: MetricTile(label: 'Order value', value: _rs(o['gross_order_value_paise']), info: '${def['gross_order_value']}')),
              const SizedBox(width: T.s12),
              Expanded(child: MetricTile(label: 'Money received', value: _rs(o['captured_revenue_paise']), info: '${def['captured_revenue']}')),
            ]),
            const SizedBox(height: T.s12),
            Row(children: [
              Expanded(child: MetricTile(label: 'Refunds', value: _rs(o['refunds_paise']), info: '${def['refunds']}')),
              const SizedBox(width: T.s12),
              Expanded(child: MetricTile(label: 'Discounts given', value: _rs(o['discounts_paise']), info: '${def['discounts']}')),
            ]),
            const SizedBox(height: T.s12),
            MetricTile(label: 'Returns', value: o['return_rate_per_100_orders'] == null ? '-' : '${o['return_rate_per_100_orders']}%', info: '${def['return_rate']}', hint: '${o['return_requests']} requests'),
          ]);
        }),
        if ((o['daily'] as List).isNotEmpty) ...[const SectionTitle('Orders by day'), AppCard(child: _bars(o['daily'] as List))],
        const SectionTitle('How customers paid'),
        AppCard(child: Builder(builder: (_) {
          final m = o['payment_mix'] as Map;
          return Column(children: [
            Row(children: [const Expanded(child: Text('Paid online')), Text('${m['online_orders']} orders · ${_rs(m['online_value_paise'])}', style: T.bodyStrong)]),
            const SizedBox(height: T.s8),
            Row(children: [const Expanded(child: Text('Cash on delivery')), Text('${m['cod_orders']} orders · ${_rs(m['cod_value_paise'])}', style: T.bodyStrong)]),
          ]);
        })),
        if (pr != null && (pr!['best_selling'] as List).isNotEmpty) ...[const SectionTitle('Best sellers'), AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (final (i, p) in (pr!['best_selling'] as List).take(5).indexed) ...[
            if (i > 0) const Divider(),
            Padding(padding: const EdgeInsets.all(T.s16), child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${p['title']}', style: T.bodyStrong), Text('${p['available']} left in stock', style: T.caption)])),
              Text('${p['units']} sold', style: T.bodySmall), const SizedBox(width: T.s12), Text(_rs(p['revenue_paise']), style: T.bodyStrong),
            ])),
          ],
        ]))],
        if (pr != null && (pr!['slow_moving'] as List).isNotEmpty) ...[const SectionTitle('Slow movers'), AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (final (i, p) in (pr!['slow_moving'] as List).take(5).indexed) ...[
            if (i > 0) const Divider(),
            Padding(padding: const EdgeInsets.all(T.s16), child: Row(children: [
              Expanded(child: Text('${p['title']}', style: T.bodyStrong)), Text('${p['units']} sold · ${p['available']} in stock', style: T.bodySmall),
            ])),
          ],
        ]))],
        if (cu != null) ...[const SectionTitle('Customers'), Row(children: [
          Expanded(child: MetricTile(label: 'New', value: '${cu!['new_customers']}', info: '${(cu!['definitions'] as Map)['new_customers']}')),
          const SizedBox(width: T.s12),
          Expanded(child: MetricTile(label: 'Returning', value: '${cu!['repeat_customers']}', info: '${(cu!['definitions'] as Map)['repeat_customers']}')),
        ]), const SizedBox(height: T.s12), MetricTile(label: 'Repeat purchase rate', value: cu!['repeat_purchase_rate'] == null ? '-' : '${((cu!['repeat_purchase_rate'] as num) * 100).round()}%', info: '${(cu!['definitions'] as Map)['repeat_purchase_rate']}')],
        if (op != null) ...[const SectionTitle('To do'), AppCard(child: Builder(builder: (_) {
          final pd = op!['pending'] as Map;
          return Column(children: [
            Row(children: [const Expanded(child: Text('Cash to collect on delivery')), Text(_rs(pd['cod_to_collect_paise']), style: T.bodyStrong)]),
            const SizedBox(height: T.s8),
            Row(children: [const Expanded(child: Text('Online orders waiting for payment')), Text('${pd['unpaid_online_orders']}', style: T.bodyStrong)]),
            const SizedBox(height: T.s8),
            Row(children: [const Expanded(child: Text('Refunds to send')), Text('${pd['refunds_pending']}', style: T.bodyStrong)]),
            const SizedBox(height: T.s8),
            Row(children: [const Expanded(child: Text('Average time to ship')), Text(op!['processing_hours'] == null ? '-' : '${op!['processing_hours']} hours', style: T.bodyStrong)]),
          ]);
        }))],
        const SectionTitle('Not measured yet'),
        const AppCard(child: Text('Store visits and conversion rate are not shown because visits are not tracked. Courier return rate (RTO) needs courier tracking, which is not connected.', style: T.bodySmall)),
      ])),
    );
  }
}

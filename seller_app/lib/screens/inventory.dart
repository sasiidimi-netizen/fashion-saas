import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<InventoryScreen> createState() => _InvState();
}

class _InvState extends State<InventoryScreen> {
  Map? data; String? err;
  String q = '', state = '';
  final search = TextEditingController();
  Ctx get c => widget.ctx;

  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final params = [if (q.isNotEmpty) 'q=${Uri.encodeQueryComponent(q)}', if (state.isNotEmpty) 'state=$state'];
      final j = await c.api.call('GET', '${c.base}/inventory${params.isEmpty ? '' : '?${params.join('&')}'}');
      if (mounted) setState(() { data = j; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> adjust(Map item) async {
    final delta = TextEditingController(), note = TextEditingController();
    String reason = 'restock';
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (cx) => StatefulBuilder(builder: (cx, ss) => Padding(
      padding: EdgeInsets.fromLTRB(T.inset, T.s16, T.inset, MediaQuery.of(cx).viewInsets.bottom + T.s16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Adjust stock · ${item['sku']}', style: T.bodyStrong), const SizedBox(height: 4),
        Text('On hand ${item['on_hand']} · reserved ${item['reserved']}', style: T.caption), const SizedBox(height: T.s12),
        TextField(controller: delta, keyboardType: const TextInputType.numberWithOptions(signed: true), decoration: const InputDecoration(labelText: 'Change (+ received, - damaged/lost)', hintText: 'e.g. 10 or -2')),
        const SizedBox(height: T.s12),
        DropdownButtonFormField<String>(value: reason, decoration: const InputDecoration(labelText: 'Reason (required)'),
          items: const [('restock', 'Received stock'), ('damage', 'Damaged'), ('correction', 'Correction'), ('return', 'Return restock'), ('sample', 'Sample'), ('other', 'Other')]
              .map((e) => DropdownMenuItem(value: e.$1, child: Text(e.$2))).toList(),
          onChanged: (v) => ss(() => reason = v ?? 'restock')),
        const SizedBox(height: T.s12),
        TextField(controller: note, decoration: const InputDecoration(labelText: 'Supplier / reference note (optional)')),
        const SizedBox(height: T.s16),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
          final n = int.tryParse(delta.text.trim());
          if (n == null || n == 0) { toast(cx, 'Enter a non-zero change'); return; }
          Navigator.pop(cx, true);
        }, child: const Text('Save adjustment'))),
      ]))));
    if (ok != true) return;
    final n = int.parse(delta.text.trim());
    final r = await guard(context, () => c.api.call('POST', '${c.base}/variants/${item['id']}/stock', {'delta': n, 'reason': reason, 'note': note.text.trim()}));
    if (r != null) { toast(context, 'Stock updated'); load(); }
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    return Scaffold(
      appBar: AppBar(title: const Text('Inventory'), actions: [
        IconButton(tooltip: 'Stock history', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LedgerScreen(c))), icon: const Icon(Icons.history_rounded)),
      ]),
      body: d == null
          ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
          : RefreshIndicator(color: T.primary, onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
              Row(children: [
                Expanded(child: MetricTile(label: 'Variants', value: '${d['totals']['variants']}')),
                const SizedBox(width: T.s12),
                Expanded(child: MetricTile(label: 'Low stock', value: '${d['totals']['low_stock']}')),
                const SizedBox(width: T.s12),
                Expanded(child: MetricTile(label: 'Out of stock', value: '${d['totals']['out_of_stock']}')),
              ]),
              const SizedBox(height: T.s16),
              TextField(controller: search, decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: 'Search product or SKU', suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: () { q = search.text.trim(); load(); })), onSubmitted: (v) { q = v.trim(); load(); }),
              const SizedBox(height: T.s12),
              SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                for (final f in const [['', 'All'], ['ok', 'In stock'], ['low', 'Low'], ['out', 'Out']])
                  Padding(padding: const EdgeInsets.only(right: T.s8), child: ChoiceChip(label: Text(f[1]), selected: state == f[0], onSelected: (_) { state = f[0]; load(); })),
              ])),
              const SizedBox(height: T.s12),
              if ((d['items'] as List).isEmpty) const EmptyState(icon: Icons.inventory_2_outlined, title: 'Nothing matches', body: 'Try another search or filter.')
              else AppCard(padding: EdgeInsets.zero, child: Column(children: [
                for (var i = 0; i < (d['items'] as List).length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  () { final it = (d['items'] as List)[i] as Map;
                    return ListTile(
                      title: Text('${it['title']}', style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${it['sku']}${'${it['size']}'.isEmpty ? '' : ' · ${it['size']}'}${it['category_name'] != null ? ' · ${it['category_name']}' : ''}', style: T.caption),
                      leading: Pill(it['state'] == 'out' ? 'Out' : (it['state'] == 'low' ? 'Low' : '${it['available']}'), tone: it['state'] == 'out' ? Tone.error : (it['state'] == 'low' ? Tone.warning : Tone.success)),
                      trailing: const Icon(Icons.tune_rounded, color: T.muted),
                      onTap: () => adjust(it),
                    ); }(),
                ],
              ])),
            ])),
    );
  }
}

class LedgerScreen extends StatefulWidget {
  const LedgerScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<LedgerScreen> createState() => _LedgerState();
}

class _LedgerState extends State<LedgerScreen> {
  List<Map>? rows; String? err; String reason = '';
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await widget.ctx.api.call('GET', '${widget.ctx.base}/inventory/ledger${reason.isEmpty ? '' : '?reason=$reason'}');
      if (mounted) setState(() { rows = (j['entries'] as List).cast<Map>(); err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  String _label(String r) => switch (r) {
        'initial' => 'Initial stock', 'restock' => 'Received stock', 'sale' => 'Order sale', 'return' => 'Return restock',
        'damage' => 'Damaged', 'correction' => 'Correction', 'import' => 'Import', 'sample' => 'Sample', 'other' => 'Other',
        'reservation' => 'Order reservation', 'reservation_release' => 'Cancellation release', _ => r,
      };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Stock history'), actions: [
      IconButton(tooltip: 'Copy as CSV', onPressed: () async {
        final r = await guard(context, () => widget.ctx.api.callText('${widget.ctx.base}/inventory/ledger?format=csv'));
        if (r != null) { await Clipboard.setData(ClipboardData(text: '$r')); if (mounted) toast(context, 'CSV copied'); }
      }, icon: const Icon(Icons.copy_rounded)),
    ]),
    body: rows == null
        ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
        : ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
            SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
              for (final f in const ['', 'restock', 'sale', 'return', 'damage', 'correction', 'reservation'])
                Padding(padding: const EdgeInsets.only(right: T.s8), child: ChoiceChip(label: Text(f.isEmpty ? 'All' : _label(f)), selected: reason == f, onSelected: (_) { reason = f; load(); })),
            ])),
            const SizedBox(height: T.s12),
            if (rows!.isEmpty) const EmptyState(icon: Icons.history_rounded, title: 'No movements yet', body: 'Stock changes, order sales and cancellations appear here.')
            else AppCard(padding: EdgeInsets.zero, child: Column(children: [
              for (var i = 0; i < rows!.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  leading: Icon(int.parse('${rows![i]['delta']}') < 0 ? Icons.south_rounded : (int.parse('${rows![i]['delta']}') > 0 ? Icons.north_rounded : Icons.pause_rounded),
                      size: 18, color: int.parse('${rows![i]['delta']}') < 0 ? T.error : T.primary),
                  title: Text('${rows![i]['title']} · ${rows![i]['sku']}', style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${_label('${rows![i]['reason']}')}${'${rows![i]['note']}'.isEmpty ? '' : ' · ${rows![i]['note']}'} · by ${rows![i]['actor']} · ${'${rows![i]['at']}'.substring(0, 10)}', style: T.caption),
                  trailing: Text('${int.parse('${rows![i]['delta']}') > 0 ? '+' : ''}${rows![i]['delta']} → ${rows![i]['balance_after']}', style: T.bodySmall),
                ),
              ],
            ])),
          ]));
}

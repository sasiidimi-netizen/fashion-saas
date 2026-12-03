import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

const _label = {
  'requested': 'New request', 'approved': 'Waiting for item', 'rejected': 'Rejected', 'received': 'Received', 'inspected': 'Inspected',
  'refund_pending': 'Refund pending', 'refunded': 'Refunded', 'exchange_processing': 'Exchange processing', 'completed': 'Completed', 'cancelled': 'Cancelled',
};
const _reason = {
  'size_too_small': 'Size too small', 'size_too_big': 'Size too big', 'defective': 'Damaged or defective', 'wrong_item': 'Wrong item',
  'not_as_described': 'Not as described', 'changed_mind': 'Changed mind', 'other': 'Other',
};
Pill returnPill(String s) => Pill(_label[s] ?? s, tone: switch (s) {
      'requested' => Tone.info, 'approved' || 'received' || 'inspected' || 'refund_pending' || 'exchange_processing' => Tone.warning,
      'completed' || 'refunded' => Tone.success, 'rejected' || 'cancelled' => Tone.error, _ => Tone.neutral });
String _rs(dynamic paise) { final p = int.tryParse('$paise') ?? 0; return '₹${p % 100 == 0 ? p ~/ 100 : (p / 100).toStringAsFixed(2)}'; }

class ReturnsScreen extends StatefulWidget {
  const ReturnsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<ReturnsScreen> createState() => _ReturnsState();
}

class _ReturnsState extends State<ReturnsScreen> {
  String filter = 'all';
  bool loading = true;
  List rows = [];
  String? err;
  Ctx get c => widget.ctx;
  static const chips = ['all', 'requested', 'approved', 'received', 'inspected', 'refund_pending', 'refunded', 'exchange_processing', 'completed', 'rejected'];
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final r = await c.api.call('GET', '${c.base}/returns${filter == 'all' ? '' : '?status=$filter'}');
      if (mounted) setState(() { rows = r['returns'] as List; err = null; loading = false; });
    } catch (e) { if (mounted) setState(() { err = friendly(e); loading = false; }); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Returns and exchanges'),
          actions: [IconButton(tooltip: 'Return settings', icon: const Icon(Icons.tune_rounded), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReturnSettingsScreen(c))))],
          bottom: PreferredSize(preferredSize: const Size.fromHeight(56), child: SizedBox(height: 56, child: ListView(
            scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: T.inset, vertical: T.s8),
            children: [for (final x in chips) Padding(padding: const EdgeInsets.only(right: T.s8), child: ChoiceChip(
              label: Text(x == 'all' ? 'All' : _label[x]!), selected: filter == x, onSelected: (_) { setState(() { filter = x; loading = true; }); load(); }))]))),
        ),
        body: loading ? const ListSkeleton()
            : err != null ? ErrorState(err!, onRetry: () { setState(() => loading = true); load(); })
            : RefreshIndicator(color: T.primary, onRefresh: load, child: rows.isEmpty
                ? ListView(children: [SizedBox(height: 420, child: EmptyState(icon: Icons.assignment_return_outlined, title: filter == 'all' ? 'No requests yet' : 'Nothing here',
                    body: filter == 'all' ? 'When a customer asks to return or exchange an order, it shows up here.' : 'No requests with this status.'))])
                : ListView.separated(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), itemCount: rows.length, separatorBuilder: (_, __) => const SizedBox(height: T.s8),
                    itemBuilder: (_, i) {
                      final r = rows[i] as Map;
                      return AppCard(padding: EdgeInsets.zero, child: InkWell(borderRadius: BorderRadius.circular(16), onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => ReturnDetail(c, r['id'])));
                        load();
                      }, child: Padding(padding: const EdgeInsets.all(T.s16), child: Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${r['kind'] == 'exchange' ? 'Exchange' : 'Return'} #${r['number']} · Order #${r['order_number']}', style: T.bodyStrong),
                          const SizedBox(height: 2),
                          Text('${r['customer_name']} · ${r['item_count']} item${r['item_count'] == 1 ? '' : 's'} · ${_reason[r['reason']] ?? r['reason']}', style: T.caption),
                        ])),
                        returnPill('${r['status']}'),
                      ]))));
                    })),
      );
}

class ReturnDetail extends StatefulWidget {
  const ReturnDetail(this.ctx, this.id, {super.key});
  final Ctx ctx;
  final String id;
  @override
  State<ReturnDetail> createState() => _ReturnDetailState();
}

class _ReturnDetailState extends State<ReturnDetail> {
  Map? r;
  String? err;
  bool busy = false;
  Ctx get c => widget.ctx;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await c.api.call('GET', '${c.base}/returns/${widget.id}');
      if (mounted) setState(() { r = j; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> go(String to, {String note = '', Map<String, dynamic> extra = const {}}) async {
    setState(() => busy = true);
    final ok = await guard(context, () => c.api.call('POST', '${c.base}/returns/${widget.id}/transition', {'to': to, 'note': note, ...extra}));
    if (!mounted) return;
    setState(() => busy = false);
    if (ok != null) { toast(context, 'Updated'); load(); }
  }

  Future<String?> _note(String title, String hint, {bool required = false}) async {
    final ctl = TextEditingController();
    final res = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (x) => Padding(
      padding: EdgeInsets.fromLTRB(T.inset, 0, T.inset, MediaQuery.of(x).viewInsets.bottom + T.s20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: T.section), const SizedBox(height: T.s12),
        TextField(controller: ctl, minLines: 2, maxLines: 4, maxLength: 500, decoration: InputDecoration(labelText: hint)),
        const SizedBox(height: T.s12),
        FilledButton(onPressed: () { if (required && ctl.text.trim().isEmpty) return; Navigator.pop(x, ctl.text.trim()); }, child: const Text('Confirm')),
        const SizedBox(height: T.s8),
        OutlinedButton(onPressed: () => Navigator.pop(x), child: const Text('Go back')),
      ])));
    return res;
  }

  Future<void> reject() async { final n = await _note('Reject this request', 'Reason shown to the customer', required: true); if (n != null) go('rejected', note: n); }

  Future<void> inspect() async {
    var restock = true;
    final ok = await showModalBottomSheet<bool>(context: context, showDragHandle: true, useSafeArea: true, builder: (x) => StatefulBuilder(builder: (x, set) => Padding(
      padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Item checked', style: T.section), const SizedBox(height: T.s8),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: restock, onChanged: (v) => set(() => restock = v), title: const Text('Add back to stock'), subtitle: const Text('Turn off if the item is damaged.')),
        const SizedBox(height: T.s12),
        FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('Confirm')),
        const SizedBox(height: T.s8),
        OutlinedButton(onPressed: () => Navigator.pop(x), child: const Text('Go back')),
      ]))));
    if (ok == true) go('inspected', extra: {'restock': restock});
  }

  Future<void> refund() async {
    final max = int.tryParse('${r!['items_value_paise']}') ?? 0;
    final ctl = TextEditingController(text: _rs(max).substring(1));
    final res = await showModalBottomSheet<int>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (x) => Padding(
      padding: EdgeInsets.fromLTRB(T.inset, 0, T.inset, MediaQuery.of(x).viewInsets.bottom + T.s20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Refund amount', style: T.section), const SizedBox(height: T.s12),
        TextField(controller: ctl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(prefixText: '₹ ', helperText: 'Up to ${_rs(max)} (value of the items).')),
        const SizedBox(height: T.s12),
        FilledButton(onPressed: () { final p = parseRupees(ctl.text); if (p == null || p <= 0 || p > max) return; Navigator.pop(x, p); }, child: const Text('Confirm')),
        const SizedBox(height: T.s8),
        OutlinedButton(onPressed: () => Navigator.pop(x), child: const Text('Go back')),
      ])));
    if (res != null) go('refund_pending', extra: {'refund_paise': res});
  }

  Widget _action(String to) {
    final k = r!['kind'];
    switch (to) {
      case 'approved': return FilledButton(onPressed: busy ? null : () => go('approved'), child: const Text('Approve request'));
      case 'received': return FilledButton(onPressed: busy ? null : () => go('received'), child: const Text('Mark item received'));
      case 'inspected': return FilledButton(onPressed: busy ? null : inspect, child: const Text('Item checked'));
      case 'refund_pending': return FilledButton(onPressed: busy ? null : refund, child: const Text('Start refund'));
      case 'exchange_processing': return FilledButton(onPressed: busy ? null : () => go('exchange_processing'), child: const Text('Send replacement'));
      case 'refunded': return FilledButton(onPressed: busy ? null : () async {
          final ok = await confirmSheet(context, title: 'Send ${_rs(r!['refund_paise'])}?', body: r!['payment_method'] == 'online' && r!['payment_status'] == 'paid' ? 'The money goes back to the customer\'s original payment.' : 'Pay the customer back yourself (UPI or bank). This records it as done.', confirm: 'Mark refunded');
          if (ok) go('refunded');
        }, child: const Text('Mark refunded'));
      case 'completed': return FilledButton(onPressed: busy ? null : () => go('completed'), child: Text(k == 'exchange' ? 'Exchange completed' : 'Close request'));
      case 'rejected': return OutlinedButton(onPressed: busy ? null : reject, child: const Text('Reject'));
      case 'cancelled': return TextButton(onPressed: busy ? null : () async { if (await confirmSheet(context, title: 'Cancel this request?', body: 'The units become available for a new request.', confirm: 'Cancel request', destructive: true)) go('cancelled'); }, child: const Text('Cancel request'));
    }
    return const SizedBox();
  }

  @override
  Widget build(BuildContext context) {
    final d = r;
    if (d == null) return Scaffold(appBar: AppBar(title: const Text('Request')), body: err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton());
    final next = [for (final n in (d['next'] as List)) '$n'];
    final primary = next.where((n) => !['rejected', 'cancelled'].contains(n)).toList();
    final secondary = next.where((n) => ['rejected', 'cancelled'].contains(n)).toList();
    return Scaffold(
      appBar: AppBar(title: Text('${d['kind'] == 'exchange' ? 'Exchange' : 'Return'} #${d['number']}')),
      body: SafeArea(child: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('Order #${d['order_number']}', style: T.bodyStrong)), returnPill('${d['status']}')]),
            const SizedBox(height: T.s8),
            Text('${d['customer_name']} · ${d['customer_phone']}', style: T.bodySmall),
            const SizedBox(height: T.s8),
            Text('Reason: ${_reason[d['reason']] ?? d['reason']}', style: T.bodySmall),
            if ('${d['description']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('"${d['description']}"', style: T.caption)),
          ])),
          const SectionTitle('Items'),
          AppCard(padding: EdgeInsets.zero, child: Column(children: [
            for (final (i, it) in (d['items'] as List).indexed) ...[
              if (i > 0) const Divider(),
              Padding(padding: const EdgeInsets.all(T.s16), child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${it['title']}', style: T.bodyStrong),
                  Text('${it['size']}${'${it['colour']}'.isEmpty ? '' : ' / ${it['colour']}'} × ${it['qty']}', style: T.caption),
                  if (it['exchange_to'] != null) Text('Exchange for ${it['exchange_to']}', style: T.caption.copyWith(color: T.primary)),
                ])),
                Text(_rs((int.tryParse('${it['unit_price_paise']}') ?? 0) * (it['qty'] as int)), style: T.bodyStrong),
              ])),
            ],
          ])),
          if (d['kind'] == 'return' && (int.tryParse('${d['refund_paise']}') ?? 0) > 0) ...[
            const SectionTitle('Refund'),
            AppCard(child: Text('${_rs(d['refund_paise'])}${d['refund_method'] == null ? ' (pending)' : d['refund_method'] == 'original_payment' ? ' sent to the original payment' : ' paid back manually'}', style: T.bodyStrong)),
          ],
          const SectionTitle('Progress'),
          AppCard(child: Column(children: [
            for (final e in (d['events'] as List)) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.check_circle_rounded, size: 18, color: T.primary), const SizedBox(width: T.s8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_label[e['to_status']] ?? '${e['to_status']}', style: T.bodySmall),
                if ('${e['note'] ?? ''}'.isNotEmpty && e['actor_type'] == 'seller') Text('${e['note']}', style: T.caption),
              ])),
              Text('${e['at']}'.substring(0, 10), style: T.caption),
            ])),
          ])),
        ])),
        if (next.isNotEmpty) Container(
          decoration: const BoxDecoration(color: T.surface, border: Border(top: BorderSide(color: T.border))),
          padding: const EdgeInsets.fromLTRB(T.inset, T.s12, T.inset, T.s12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final n in primary.where((n) => !(n == 'refund_pending' && d['kind'] != 'return') && !(n == 'exchange_processing' && d['kind'] != 'exchange'))) SizedBox(width: double.infinity, child: _action(n)),
            if (secondary.isNotEmpty) Padding(padding: const EdgeInsets.only(top: T.s8), child: Row(children: [for (final n in secondary) Expanded(child: _action(n))])),
          ])),
      ])),
    );
  }
}

class ReturnSettingsScreen extends StatefulWidget {
  const ReturnSettingsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<ReturnSettingsScreen> createState() => _RsState();
}

class _RsState extends State<ReturnSettingsScreen> {
  Map? s;
  String? err;
  bool busy = false, ret = true, exch = true;
  String ship = 'customer';
  final days = TextEditingController(), cond = TextEditingController(), non = TextEditingController();
  Ctx get c => widget.ctx;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await c.api.call('GET', '${c.base}/return-settings');
      ret = j['returns_enabled'] == true; exch = j['exchanges_enabled'] == true; ship = '${j['return_shipping']}';
      days.text = '${j['return_days']}'; cond.text = '${j['return_conditions']}'; non.text = '${j['non_returnable_note']}';
      if (mounted) setState(() => s = j);
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }
  Future<void> save() async {
    final d = int.tryParse(days.text.trim());
    if (d == null || d < 0 || d > 90) return toast(context, 'Return days must be between 0 and 90.');
    setState(() => busy = true);
    final r = await guard(context, () => c.api.call('PATCH', '${c.base}/return-settings', {'returns_enabled': ret, 'exchanges_enabled': exch, 'return_days': d, 'return_conditions': cond.text.trim(), 'non_returnable_note': non.text.trim(), 'return_shipping': ship}));
    if (!mounted) return;
    setState(() => busy = false);
    if (r != null) { toast(context, 'Saved'); Navigator.pop(context); }
  }

  @override
  Widget build(BuildContext context) {
    if (s == null) return Scaffold(appBar: AppBar(title: const Text('Return settings')), body: err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton());
    return FormPage(
      title: 'Return settings',
      action: FilledButton(onPressed: busy ? null : save, child: const Text('Save')),
      children: [
        SwitchListTile(contentPadding: EdgeInsets.zero, value: ret, onChanged: (v) => setState(() => ret = v), title: const Text('Accept returns'), subtitle: const Text('Customers can ask for a refund.')),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: exch, onChanged: (v) => setState(() => exch = v), title: const Text('Accept exchanges'), subtitle: const Text('Customers can swap for another size.')),
        const SizedBox(height: T.s8),
        TextField(controller: days, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Days after delivery', helperText: 'Customers can ask within this many days.')),
        const SizedBox(height: T.s16),
        const Text('Who pays return shipping?', style: T.bodyStrong),
        const SizedBox(height: T.s8),
        SegmentedButton<String>(segments: const [ButtonSegment(value: 'customer', label: Text('Customer')), ButtonSegment(value: 'seller', label: Text('Store'))], selected: {ship}, onSelectionChanged: (v) => setState(() => ship = v.first)),
        const SizedBox(height: T.s16),
        TextField(controller: cond, minLines: 2, maxLines: 5, maxLength: 1000, decoration: const InputDecoration(labelText: 'Condition of items', helperText: 'For example: unworn, tags attached.')),
        const SizedBox(height: T.s12),
        TextField(controller: non, minLines: 2, maxLines: 5, maxLength: 1000, decoration: const InputDecoration(labelText: 'Items that cannot be returned', helperText: 'Shown to customers before they ask.')),
      ],
    );
  }
}

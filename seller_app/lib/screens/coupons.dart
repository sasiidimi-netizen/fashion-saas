import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

String _rs(dynamic paise) { final p = int.tryParse('$paise') ?? 0; return '₹${p % 100 == 0 ? p ~/ 100 : (p / 100).toStringAsFixed(2)}'; }
String describe(Map c) {
  final v = switch (c['kind']) { 'percent' => '${c['value']}% off', 'fixed' => '${_rs(c['value'])} off', _ => 'Free shipping' };
  final min = (int.tryParse('${c['min_order_paise']}') ?? 0) > 0 ? ' · min ${_rs(c['min_order_paise'])}' : '';
  return '$v$min';
}

class CouponsScreen extends StatefulWidget {
  const CouponsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<CouponsScreen> createState() => _CouponsState();
}

class _CouponsState extends State<CouponsScreen> {
  List? rows;
  String? err;
  Ctx get c => widget.ctx;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final r = await c.api.call('GET', '${c.base}/coupons');
      if (mounted) setState(() { rows = r['coupons'] as List; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Pill _status(Map x) {
    if (x['active'] != true) return const Pill('Paused', tone: Tone.neutral);
    final end = x['ends_at'] == null ? null : DateTime.tryParse('${x['ends_at']}');
    if (end != null && end.isBefore(DateTime.now())) return const Pill('Ended', tone: Tone.error);
    if (x['total_cap'] != null && (x['redeemed'] as int) >= (x['total_cap'] as int)) return const Pill('Used up', tone: Tone.warning);
    return Pill(x['auto_apply'] == true ? 'Automatic' : 'Active', tone: Tone.success);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Discounts')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async { final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => CouponForm(c))); if (ok == true) load(); },
          icon: const Icon(Icons.add_rounded), label: const Text('New discount')),
        body: rows == null ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
            : rows!.isEmpty ? const EmptyState(icon: Icons.local_offer_outlined, title: 'No discounts yet', body: 'Create a code like WELCOME10 and share it with customers.')
            : RefreshIndicator(color: T.primary, onRefresh: load, child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, 96), itemCount: rows!.length, separatorBuilder: (_, __) => const SizedBox(height: T.s8),
                itemBuilder: (_, i) {
                  final x = rows![i] as Map;
                  return AppCard(padding: EdgeInsets.zero, child: InkWell(borderRadius: BorderRadius.circular(16),
                    onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => CouponDetail(c, x['id']))); load(); },
                    child: Padding(padding: const EdgeInsets.all(T.s16), child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${x['code']}', style: T.bodyStrong), const SizedBox(height: 2),
                        Text('${describe(x)} · used ${x['redeemed']}${x['total_cap'] == null ? '' : ' of ${x['total_cap']}'}', style: T.caption),
                      ])),
                      _status(x),
                    ]))));
                })),
      );
}

class CouponDetail extends StatefulWidget {
  const CouponDetail(this.ctx, this.id, {super.key});
  final Ctx ctx;
  final String id;
  @override
  State<CouponDetail> createState() => _CouponDetailState();
}

class _CouponDetailState extends State<CouponDetail> {
  Map? d;
  String? err;
  Ctx get c => widget.ctx;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final j = await c.api.call('GET', '${c.base}/coupons/${widget.id}/usage'); if (mounted) setState(() => d = j); }
    catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }
  Future<void> toggle(bool v) async {
    final r = await guard(context, () => c.api.call('PATCH', '${c.base}/coupons/${widget.id}', {'active': v}));
    if (r != null) load();
  }

  @override
  Widget build(BuildContext context) {
    if (d == null) return Scaffold(appBar: AppBar(title: const Text('Discount')), body: err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton());
    final cp = d!['coupon'] as Map, reds = d!['redemptions'] as List;
    return Scaffold(
      appBar: AppBar(title: Text('${cp['code']}')),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(describe(cp), style: T.section),
          const SizedBox(height: T.s8),
          if (cp['max_discount_paise'] != null) Text('Up to ${_rs(cp['max_discount_paise'])} per order', style: T.bodySmall),
          if (cp['per_customer_limit'] != null) Text('${cp['per_customer_limit']} use per customer', style: T.bodySmall),
          if (cp['ends_at'] != null) Text('Ends ${'${cp['ends_at']}'.substring(0, 10)}', style: T.bodySmall),
          if ((cp['product_ids'] as List).isNotEmpty || (cp['category_ids'] as List).isNotEmpty) const Text('Only for selected products or categories', style: T.bodySmall),
          const SizedBox(height: T.s8),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: cp['active'] == true, onChanged: toggle, title: const Text('Active')),
        ])),
        const SectionTitle('Usage'),
        Row(children: [
          Expanded(child: MetricTile(label: 'Times used', value: '${reds.length}')),
          const SizedBox(width: T.s12),
          Expanded(child: MetricTile(label: 'Discount given', value: _rs(d!['total_discount_paise']))),
        ]),
        const SizedBox(height: T.s12),
        if (reds.isEmpty) const Text('Nobody has used this code yet.', style: T.caption)
        else AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (final (i, x) in reds.indexed) ...[
            if (i > 0) const Divider(),
            Padding(padding: const EdgeInsets.all(T.s16), child: Row(children: [
              Expanded(child: Text('Order #${x['order_number']}${x['status'] == 'cancelled' ? ' (cancelled)' : ''}', style: T.bodySmall)),
              Text('-${_rs(x['amount_paise'])}', style: T.bodyStrong),
            ])),
          ],
        ])),
      ]),
    );
  }
}

class CouponForm extends StatefulWidget {
  const CouponForm(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<CouponForm> createState() => _CouponFormState();
}

class _CouponFormState extends State<CouponForm> {
  final code = TextEditingController(), value = TextEditingController(), minOrder = TextEditingController(), cap = TextEditingController(), perCust = TextEditingController(), maxOff = TextEditingController();
  String kind = 'percent';
  bool auto = false, busy = false;
  DateTime? ends;
  String? err;

  Future<void> save() async {
    final c = code.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9_-]{3,24}$').hasMatch(c)) return setState(() => err = 'Code needs 3 to 24 letters or numbers.');
    int? val = kind == 'percent' ? int.tryParse(value.text.trim()) : kind == 'fixed' ? parseRupees(value.text) : 0;
    if (kind == 'percent' && (val == null || val < 1 || val > 100)) return setState(() => err = 'Percent must be between 1 and 100.');
    if (kind == 'fixed' && (val == null || val < 1)) return setState(() => err = 'Enter the amount off in rupees.');
    final min = minOrder.text.trim().isEmpty ? 0 : parseRupees(minOrder.text);
    final mo = maxOff.text.trim().isEmpty ? null : parseRupees(maxOff.text);
    if (min == null || (maxOff.text.trim().isNotEmpty && (mo == null || mo < 1))) return setState(() => err = 'Check the rupee amounts.');
    final capN = cap.text.trim().isEmpty ? null : int.tryParse(cap.text.trim());
    final pc = perCust.text.trim().isEmpty ? null : int.tryParse(perCust.text.trim());
    if ((cap.text.trim().isNotEmpty && (capN == null || capN < 1)) || (perCust.text.trim().isNotEmpty && (pc == null || pc < 1))) return setState(() => err = 'Limits must be 1 or more.');
    setState(() { busy = true; err = null; });
    try {
      await widget.ctx.api.call('POST', '${widget.ctx.base}/coupons', {
        'code': c, 'kind': kind, 'value': val, 'min_order_paise': min, 'auto_apply': auto,
        if (mo != null && kind == 'percent') 'max_discount_paise': mo, if (capN != null) 'total_cap': capN, if (pc != null) 'per_customer_limit': pc,
        if (ends != null) 'ends_at': DateTime(ends!.year, ends!.month, ends!.day, 23, 59, 59).toUtc().toIso8601String(),
      });
      if (mounted) { toast(context, 'Discount created'); Navigator.pop(context, true); }
    } catch (e) {
      if (mounted) setState(() { busy = false; err = e is ApiError && e.code == 'code_exists' ? 'You already have a discount with this code.' : friendly(e); });
    }
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: 'New discount',
        action: FilledButton(onPressed: busy ? null : save, child: const Text('Create discount')),
        children: [
          const SizedBox(height: T.s8),
          TextField(controller: code, textCapitalization: TextCapitalization.characters, maxLength: 24, decoration: const InputDecoration(labelText: 'Code', helperText: 'Customers type this at checkout.', counterText: '')),
          const SizedBox(height: T.s16),
          SegmentedButton<String>(segments: const [ButtonSegment(value: 'percent', label: Text('Percent')), ButtonSegment(value: 'fixed', label: Text('Amount')), ButtonSegment(value: 'free_shipping', label: Text('Free shipping'))],
              selected: {kind}, onSelectionChanged: (v) => setState(() => kind = v.first)),
          const SizedBox(height: T.s16),
          if (kind != 'free_shipping') TextField(controller: value, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: kind == 'percent' ? 'Percent off' : 'Amount off', suffixText: kind == 'percent' ? '%' : null, prefixText: kind == 'fixed' ? '₹ ' : null)),
          if (kind == 'percent') ...[const SizedBox(height: T.s12), TextField(controller: maxOff, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Most it can take off (optional)', prefixText: '₹ '))],
          const SizedBox(height: T.s12),
          TextField(controller: minOrder, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Minimum order (optional)', prefixText: '₹ ')),
          const SizedBox(height: T.s12),
          TextField(controller: cap, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total uses allowed (optional)')),
          const SizedBox(height: T.s12),
          TextField(controller: perCust, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Uses per customer (optional)')),
          const SizedBox(height: T.s12),
          ListTile(contentPadding: EdgeInsets.zero, title: const Text('Last day'), subtitle: Text(ends == null ? 'No end date' : '${ends!.day}/${ends!.month}/${ends!.year}'),
            trailing: ends == null ? const Icon(Icons.calendar_today_outlined) : IconButton(tooltip: 'Clear date', icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => ends = null)),
            onTap: () async { final d = await showDatePicker(context: context, initialDate: DateTime.now().add(const Duration(days: 30)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 730))); if (d != null) setState(() => ends = d); }),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: auto, onChanged: (v) => setState(() => auto = v), title: const Text('Apply automatically'), subtitle: const Text('No code needed. The best automatic discount is used. One discount per order.')),
          if (err != null) Padding(padding: const EdgeInsets.only(top: T.s8), child: Text(err!, style: T.caption.copyWith(color: T.error))),
        ],
      );
}

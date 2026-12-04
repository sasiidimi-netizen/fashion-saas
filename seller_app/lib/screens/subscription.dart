import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

String _rs(dynamic paise) { final p = int.tryParse('$paise') ?? 0; return '₹${p % 100 == 0 ? p ~/ 100 : (p / 100).toStringAsFixed(2)}'; }
String _date(dynamic iso) => (iso == null || '$iso'.length < 10) ? '—' : '$iso'.substring(0, 10);

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<SubscriptionScreen> createState() => _SubState();
}

class _SubState extends State<SubscriptionScreen> {
  Map? bill, plans;
  String? err;
  Ctx get c => widget.ctx;

  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await c.api.call('GET', '${c.base}/billing');
      final pl = await c.api.call('GET', '${c.base}/billing/plans');
      if (mounted) setState(() { bill = j; plans = pl; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Color _statusColor(String s) => s == 'active' ? T.primary : s == 'grace' ? T.info : T.error;
  String _statusText(String s) => switch (s) {
        'active' => 'Active', 'grace' => 'Grace period', 'cancelled' => 'Cancelled', 'expired' => 'Read-only', _ => s };

  Future<void> _changePlan(Map plan) async {
    final cur = '${bill!['subscription']['plan']['code']}';
    if (plan['code'] == cur) return;
    final prev = await guard(context, () => c.api.call('GET', '${c.base}/billing/change-preview?plan_code=${plan['code']}'));
    if (prev == null || !mounted) return;
    final label = prev['effective'] == 'immediate' ? 'Change now' : 'Schedule';
    final ok = await showModalBottomSheet<bool>(context: context, showDragHandle: true, builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${prev['effective'] == 'immediate' ? 'Switch to' : 'Downgrade to'} ${plan['name']}', style: T.title), const SizedBox(height: T.s12),
        Text('${prev['explanation']}', style: T.bodySmall), const SizedBox(height: T.s20),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(label))),
      ])));
    if (ok != true || !mounted) return;
    final r = await guard(context, () => c.api.call('POST', '${c.base}/billing/change-plan', {'plan_code': plan['code']}));
    if (r == null || !mounted) return;
    load();
    await showModalBottomSheet(context: context, showDragHandle: true, builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Plan updated', style: T.title), const SizedBox(height: T.s12),
        Text('${r['explanation']}', style: T.bodySmall), const SizedBox(height: T.s12),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))),
      ])));
  }

  Future<void> _cancel() async {
    final sub = bill!['subscription'] as Map;
    final until = sub['renews_at'];
    final ok = await confirmSheet(context, title: 'Cancel subscription?',
        body: until != null
            ? 'Full access continues until ${_date(until)} (already paid for). After that the store becomes read-only. Your products, orders and customer data are never deleted.'
            : 'You are on the free plan. Cancelling changes nothing about your access.',
        confirm: 'Cancel subscription', destructive: true, cancel: 'Keep plan');
    if (!ok || !mounted) return;
    final r = await guard(context, () => c.api.call('POST', '${c.base}/billing/cancel', {'confirm': true}));
    if (r != null) { toast(context, 'Subscription cancelled'); load(); }
  }

  Future<void> _pay(Map inv) async {
    final r = await guard(context, () => c.api.call('POST', '${c.base}/billing/pay', {'invoice_id': inv['id']}));
    if (r != null) { toast(context, 'Paid'); load(); }
  }

  @override
  Widget build(BuildContext context) {
    if (bill == null) return Scaffold(appBar: AppBar(title: const Text('Subscription')), body: err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton());
    final sub = bill!['subscription'] as Map;
    final plan = sub['plan'] as Map;
    final ent = (plan['entitlements'] as Map?) ?? {};
    final invoices = (bill!['invoices'] as List).cast<Map>();
    final status = '${sub['status']}';
    return Scaffold(
      appBar: AppBar(title: const Text('Subscription')),
      body: RefreshIndicator(color: T.primary, onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
        if (status == 'grace' || status == 'expired')
          AppCard(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.warning_amber_rounded, color: _statusColor(status)), const SizedBox(width: T.s12),
            Expanded(child: Text(status == 'grace'
                ? 'A renewal payment failed. Full access continues until ${_date(sub['grace_until'])}. Pay the failed invoice below to keep going.'
                : 'The store is read-only until billing is fixed. Everything is still visible and nothing has been deleted.', style: T.bodySmall)),
          ])),
        Container(
          width: double.infinity, padding: const EdgeInsets.all(T.s20),
          decoration: BoxDecoration(color: T.ink, borderRadius: BorderRadius.circular(T.rHero)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('CURRENT PLAN', style: T.heroOverline)),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: _statusColor(status).withValues(alpha: 0.18), borderRadius: BorderRadius.circular(T.rChip)),
                  child: Text(_statusText(status), style: T.caption.copyWith(color: const Color(0xFFFAF9F4), fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: T.s8),
            Text('${plan['name']}', style: T.heroMetric.copyWith(fontSize: 26)),
            const SizedBox(height: 2),
            Text('${_rs(plan['price_paise'])} per month', style: T.heroBody),
            if (sub['renews_at'] != null) Text('Renews on ${_date(sub['renews_at'])}', style: T.heroBody.copyWith(fontSize: 12)),
            if (sub['cancelled_at'] != null) Text('Cancelled on ${_date(sub['cancelled_at'])} · access until ${_date(sub['renews_at'])}', style: T.heroBody.copyWith(fontSize: 12)),
            const SizedBox(height: T.s16),
            Container(height: 3, width: 44, decoration: BoxDecoration(color: T.signal, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: T.s12),
            Text('Included', style: T.heroBody.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text('Up to ${ent['max_products'] ?? '—'} products · ${ent['max_staff'] ?? '—'} team members · ${ent['analytics'] ?? 'basic'} analytics', style: T.heroBody),
          ]),
        ),
        const SectionTitle('Plans'),
        for (final p in (plans!['plans'] as List).cast<Map>()) ...[
          AppCard(child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['name']} · ${_rs(p['price_paise'])}/mo', style: T.bodyStrong),
              Text('${(p['entitlements'] as Map?)?['max_products'] ?? '—'} products · ${(p['entitlements'] as Map?)?['max_staff'] ?? '—'} team', style: T.caption),
            ])),
            if (p['code'] == '${plan['code']}')
              const Padding(padding: EdgeInsets.all(8), child: Text('Current', style: TextStyle(color: T.primary, fontWeight: FontWeight.w600)))
            else
              TextButton(onPressed: () => _changePlan(p), child: Text((int.tryParse('${p['price_paise']}') ?? 0) > (int.tryParse('${plan['price_paise']}') ?? 0) ? 'Upgrade' : 'Downgrade')),
          ])),
        ],
        const SectionTitle('Billing history'),
        if (invoices.isEmpty)
          const AppCard(child: Text('No payments yet.', style: T.bodySmall))
        else
          AppCard(padding: EdgeInsets.zero, child: Column(children: [
            for (var i = 0; i < invoices.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              ListTile(
                title: Text('${_rs(invoices[i]['amount_paise'])} · ${invoices[i]['kind']}', style: T.bodyStrong),
                subtitle: Text('${_date(invoices[i]['created_at'])}${'${invoices[i]['note']}'.isNotEmpty ? ' · ${invoices[i]['note']}' : ''}', style: T.caption),
                trailing: invoices[i]['status'] == 'paid'
                    ? const Text('Paid', style: TextStyle(color: T.primary, fontWeight: FontWeight.w600))
                    : TextButton(onPressed: () => _pay(invoices[i]), child: Text(invoices[i]['status'] == 'failed' ? 'Retry' : 'Pay')),
              ),
            ],
          ])),
        if (status != 'cancelled' && '${plan['code']}' != 'free') ...[
          const SizedBox(height: T.s16),
          Center(child: TextButton(onPressed: _cancel, child: const Text('Cancel subscription', style: TextStyle(color: T.error)))),
        ],
        const SizedBox(height: T.s16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: T.info), const SizedBox(width: 8),
          Expanded(child: Text('${sub['expiry_policy']}', style: T.caption)),
        ]),
        const SizedBox(height: T.s8),
        const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.science_outlined, size: 18, color: T.muted), SizedBox(width: 8),
          Expanded(child: Text('Payments run in test mode until a billing provider is connected. No real money moves.', style: T.caption)),
        ]),
      ])),
    );
  }
}

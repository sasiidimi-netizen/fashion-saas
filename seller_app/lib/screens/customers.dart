import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';
import 'orders.dart';

String _rs(dynamic paise) { final p = int.tryParse('$paise') ?? 0; return '₹${p % 100 == 0 ? p ~/ 100 : (p / 100).toStringAsFixed(2)}'; }
String _date(dynamic iso) => '$iso'.length >= 10 ? '$iso'.substring(0, 10) : '$iso';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<CustomersScreen> createState() => _CustomersState();
}

class _CustomersState extends State<CustomersScreen> {
  final search = TextEditingController();
  List? rows;
  bool canOpen = true;
  String? err;
  Ctx get c => widget.ctx;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final q = search.text.trim();
      final r = await c.api.call('GET', '${c.base}/customers${q.isEmpty ? '' : '?q=${Uri.encodeQueryComponent(q)}'}');
      if (mounted) setState(() { rows = r['customers'] as List; canOpen = r['can_open'] == true; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Customers'), bottom: PreferredSize(preferredSize: const Size.fromHeight(64), child: Padding(
          padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s8),
          child: TextField(controller: search, textInputAction: TextInputAction.search, onSubmitted: (_) => load(),
              decoration: InputDecoration(hintText: 'Search name, phone or email', prefixIcon: const Icon(Icons.search_rounded), suffixIcon: search.text.isEmpty ? null : IconButton(tooltip: 'Clear', icon: const Icon(Icons.close_rounded), onPressed: () { search.clear(); load(); })))))),
        body: rows == null ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
            : rows!.isEmpty ? EmptyState(icon: Icons.people_outline_rounded, title: search.text.isEmpty ? 'No customers yet' : 'No match', body: search.text.isEmpty ? 'People appear here after they place an order.' : 'Try a different name, phone or email.')
            : RefreshIndicator(color: T.primary, onRefresh: load, child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), itemCount: rows!.length, separatorBuilder: (_, __) => const SizedBox(height: T.s8),
                itemBuilder: (_, i) {
                  final x = rows![i] as Map;
                  return AppCard(padding: EdgeInsets.zero, child: InkWell(borderRadius: BorderRadius.circular(16),
                    onTap: canOpen ? () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerDetail(c, '${x['phone']}'))); load(); } : null,
                    child: Padding(padding: const EdgeInsets.all(T.s16), child: Row(children: [
                      CircleAvatar(backgroundColor: T.tint, foregroundColor: T.primary, child: Text('${x['name']}'.isEmpty ? '?' : '${x['name']}'[0].toUpperCase())),
                      const SizedBox(width: T.s12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${x['name']}', style: T.bodyStrong), Text('${x['phone']}', style: T.caption),
                      ])),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(_rs(x['total_spend_paise']), style: T.bodyStrong), Text('${x['orders']} order${x['orders'] == 1 ? '' : 's'}', style: T.caption),
                      ]),
                    ]))));
                })),
      );
}

class CustomerDetail extends StatefulWidget {
  const CustomerDetail(this.ctx, this.phone, {super.key});
  final Ctx ctx;
  final String phone;
  @override
  State<CustomerDetail> createState() => _CustomerDetailState();
}

class _CustomerDetailState extends State<CustomerDetail> {
  Map? d;
  String? err;
  final note = TextEditingController();
  Ctx get c => widget.ctx;
  String get url => '${c.base}/customers/${widget.phone}';
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final j = await c.api.call('GET', url); if (mounted) setState(() => d = j); }
    catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }
  Future<void> addNote() async {
    final t = note.text.trim();
    if (t.isEmpty) return;
    final r = await guard(context, () => c.api.call('POST', '$url/notes', {'note': t}));
    if (r != null) { note.clear(); load(); }
  }
  Future<void> marketing(bool v) async {
    final r = await guard(context, () => c.api.call('PUT', '$url/marketing', {'opted_in': v}));
    if (r != null) load();
  }
  Future<void> anonymise() async {
    final ok = await confirmSheet(context, title: 'Delete this customer\'s details?', body: 'Name, phone, email, address and notes are removed from every order. Order totals stay for your accounts. This cannot be undone.', confirm: 'Delete details', destructive: true);
    if (!ok) return;
    final r = await guard(context, () => c.api.call('POST', '$url/anonymise'));
    if (r != null && mounted) { toast(context, 'Customer details deleted'); Navigator.pop(context); }
  }

  @override
  Widget build(BuildContext context) {
    final p = d;
    if (p == null) return Scaffold(appBar: AppBar(title: const Text('Customer')), body: err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton());
    final consent = p['consent'] as Map;
    return Scaffold(
      appBar: AppBar(title: Text('${p['name']}')),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${p['phone']}', style: T.bodyStrong),
          if (p['email'] != null) Text('${p['email']}', style: T.bodySmall),
        ])),
        const SizedBox(height: T.s12),
        Row(children: [
          Expanded(child: MetricTile(label: 'Total spent', value: _rs(p['total_spend_paise']))),
          const SizedBox(width: T.s12),
          Expanded(child: MetricTile(label: 'Orders', value: '${p['order_count']}', hint: p['returns_count'] == 0 ? null : '${p['returns_count']} returns')),
        ]),
        const SectionTitle('Messages'),
        AppCard(child: Column(children: [
          const ListTile(contentPadding: EdgeInsets.zero, title: Text('Order updates'), subtitle: Text('Always on for orders this customer places.')),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: consent['marketing'] == true, onChanged: marketing, title: const Text('Offers and promotions'), subtitle: const Text('Only turn on if the customer agreed to get offers.')),
        ])),
        const SectionTitle('Addresses'),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (final (i, a) in (p['addresses'] as List).indexed) ...[
            if (i > 0) const Divider(),
            Padding(padding: const EdgeInsets.all(T.s16), child: Align(alignment: Alignment.centerLeft, child: Text('${a['line1']}${a['line2'] == null ? '' : ', ${a['line2']}'}, ${a['city']}, ${a['state']} ${a['pincode']}', style: T.bodySmall))),
          ],
        ])),
        const SectionTitle('Orders'),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (final (i, o) in (p['orders'] as List).indexed) ...[
            if (i > 0) const Divider(),
            InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OrderScreen(c, o['id']))).then((_) { if (mounted) load(); }), child: Padding(padding: const EdgeInsets.all(T.s16), child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Order #${o['number']}', style: T.bodyStrong), Text(_date(o['created_at']), style: T.caption)])),
              fulfilmentPill('${o['status']}'), const SizedBox(width: T.s8), Text(_rs(o['total_paise']), style: T.bodyStrong),
            ]))),
          ],
        ])),
        const SectionTitle('Notes'),
        TextField(controller: note, maxLength: 1000, minLines: 1, maxLines: 3, decoration: InputDecoration(hintText: 'Add a private note', counterText: '', suffixIcon: IconButton(tooltip: 'Save note', icon: const Icon(Icons.send_rounded), onPressed: addNote))),
        const SizedBox(height: T.s8),
        for (final n in (p['notes'] as List)) Padding(padding: const EdgeInsets.only(bottom: T.s8), child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${n['note']}', style: T.bodySmall), Text(_date(n['at']), style: T.caption)]))),
        const SizedBox(height: T.s16),
        TextButton.icon(onPressed: anonymise, icon: const Icon(Icons.delete_outline_rounded, color: T.error), label: Text('Delete this customer\'s details', style: TextStyle(color: T.error))),
      ]),
    );
  }
}

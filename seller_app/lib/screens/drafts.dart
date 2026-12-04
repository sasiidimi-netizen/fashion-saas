import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

/// Draft orders: build an order for a customer (phone or WhatsApp sale), then
/// complete it into a real order that reserves stock like any other.
class DraftsScreen extends StatefulWidget {
  const DraftsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<DraftsScreen> createState() => _DraftsState();
}

class _DraftsState extends State<DraftsScreen> {
  List<Map<String, dynamic>>? rows;
  String? loadErr;
  bool busy = false;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final j = Map<String, dynamic>.from(await widget.ctx.api.call('GET', '${widget.ctx.base}/draft-orders') as Map);
      rows = [for (final r in (j['drafts'] as List)) Map<String, dynamic>.from(r as Map)];
      if (mounted) setState(() {});
    } catch (e) { if (mounted) setState(() => loadErr = friendly(e)); }
  }

  Future<void> _complete(Map<String, dynamic> d) async {
    final ok = await confirmSheet(context, title: 'Create the order?', body: 'This reserves stock and adds order for ${d['customer']['name']} (${rupees(d['subtotal_paise'] as num)} plus shipping).', confirm: 'Create order', cancel: 'Not yet');
    if (!ok || !mounted) return;
    setState(() => busy = true);
    final r = await guard(context, () => widget.ctx.api.call('POST', '${widget.ctx.base}/draft-orders/${d['id']}/complete'));
    if (!mounted) return;
    setState(() => busy = false);
    if (r != null) { toast(context, 'Order #${(r as Map)['number']} created'); load(); }
  }

  Future<void> _remove(Map<String, dynamic> d) async {
    final ok = await confirmSheet(context, title: 'Delete this draft?', body: 'The draft for ${d['customer']['name']} is removed. No order is created.', confirm: 'Delete', destructive: true);
    if (!ok || !mounted) return;
    final r = await guard(context, () => widget.ctx.api.call('DELETE', '${widget.ctx.base}/draft-orders/${d['id']}'));
    if (r != null && mounted) { toast(context, 'Draft deleted'); load(); }
  }

  Future<void> _create() async {
    List<Map<String, dynamic>> inv = [];
    try {
      final j = Map<String, dynamic>.from(await widget.ctx.api.call('GET', '${widget.ctx.base}/inventory') as Map);
      inv = [for (final i in (j['items'] as List)) Map<String, dynamic>.from(i as Map)].where((i) => (i['available'] as num) > 0).toList();
    } catch (e) { if (mounted) toast(context, friendly(e)); return; }
    if (!mounted) return;
    final name = TextEditingController(), phone = TextEditingController(), l1 = TextEditingController(), city = TextEditingController(), state = TextEditingController(), pin = TextEditingController();
    final qty = <String, int>{};
    var method = widget.ctx.store['cod_enabled'] == false ? 'online' : 'cod';
    final saved = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (bc) => StatefulBuilder(builder: (bc, setS) {
        Widget f(TextEditingController c, String label, {TextInputType? kb, int? max}) => Padding(padding: const EdgeInsets.only(bottom: T.s12), child: TextField(controller: c, keyboardType: kb, maxLength: max, decoration: InputDecoration(labelText: label, counterText: '')));
        return Padding(
          padding: EdgeInsets.only(left: T.s16, right: T.s16, bottom: MediaQuery.of(bc).viewInsets.bottom + T.s16),
          child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('New draft order', style: T.title), const SizedBox(height: T.s12),
            f(name, 'Customer name', max: 100), f(phone, 'Mobile number', kb: TextInputType.phone, max: 10),
            f(l1, 'Address', max: 200), f(city, 'City', max: 60), f(state, 'State', max: 60), f(pin, 'PIN code', kb: TextInputType.number, max: 6),
            const Text('Items', style: T.bodyStrong), const SizedBox(height: T.s8),
            for (final i in inv) ListTile(
              dense: true, contentPadding: EdgeInsets.zero,
              title: Text('${i['title']}'), subtitle: Text('${[i['size'], i['colour']].where((x) => '$x'.isNotEmpty).join(' / ')} · ${i['available']} in stock', style: T.caption),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Less', onPressed: (qty[i['id']] ?? 0) > 0 ? () => setS(() { final n = qty[i['id']]! - 1; if (n == 0) { qty.remove(i['id']); } else { qty[i['id'] as String] = n; } }) : null, icon: const Icon(Icons.remove_circle_outline_rounded)),
                Text('${qty[i['id']] ?? 0}'),
                IconButton(tooltip: 'More', onPressed: (qty[i['id']] ?? 0) < (i['available'] as num).toInt().clamp(0, 20) ? () => setS(() => qty[i['id'] as String] = (qty[i['id']] ?? 0) + 1) : null, icon: const Icon(Icons.add_circle_outline_rounded)),
              ]),
            ),
            const SizedBox(height: T.s8),
            SegmentedButton<String>(segments: const [ButtonSegment(value: 'cod', label: Text('Cash on delivery')), ButtonSegment(value: 'online', label: Text('Paid online'))], selected: {method}, onSelectionChanged: (s) => setS(() => method = s.first)),
            const SizedBox(height: T.s16),
            FilledButton(onPressed: () {
              if (name.text.trim().isEmpty) return toast(bc, 'Enter the customer name.');
              if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone.text.trim())) return toast(bc, 'Enter a valid 10-digit mobile number.');
              if (l1.text.trim().length < 3 || city.text.trim().length < 2 || state.text.trim().length < 2 || !RegExp(r'^[1-9]\d{5}$').hasMatch(pin.text.trim())) return toast(bc, 'Complete the address with a 6-digit PIN code.');
              if (qty.isEmpty) return toast(bc, 'Add at least one item.');
              Navigator.pop(bc, true);
            }, child: const Text('Save draft')),
          ])),
        );
      }),
    );
    if (saved != true || !mounted) return;
    setState(() => busy = true);
    final r = await guard(context, () => widget.ctx.api.call('POST', '${widget.ctx.base}/draft-orders', {
      'customer': {'name': name.text.trim(), 'phone': phone.text.trim()},
      'address': {'line1': l1.text.trim(), 'city': city.text.trim(), 'state': state.text.trim(), 'pincode': pin.text.trim()},
      'items': [for (final e in qty.entries) {'variant_id': e.key, 'qty': e.value}],
      'payment_method': method,
    }));
    if (!mounted) return;
    setState(() => busy = false);
    if (r != null) { toast(context, 'Draft saved'); load(); }
  }

  @override
  Widget build(BuildContext context) {
    if (rows == null) {
      return Scaffold(appBar: AppBar(title: const Text('Draft orders')), body: loadErr != null ? ErrorState(loadErr!, onRetry: () { setState(() => loadErr = null); load(); }) : const ListSkeleton());
    }
    return FormPage(
      title: 'Draft orders',
      action: FilledButton.icon(onPressed: busy ? null : _create, icon: const Icon(Icons.add_rounded), label: const Text('New draft')),
      children: [
        const Text('For orders taken by phone or chat. Create the order when the customer confirms.', style: T.caption),
        const SizedBox(height: T.s12),
        if (rows!.isEmpty)
          const AppCard(child: Padding(padding: EdgeInsets.symmetric(vertical: T.s20), child: Center(child: Text('No drafts yet.', style: T.caption))))
        else
          for (final d in rows!) Padding(
            padding: const EdgeInsets.only(bottom: T.s12),
            child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${d['customer']['name']}', style: T.bodyStrong)),
                Pill(d['status'] == 'completed' ? 'Order created' : 'Draft', tone: d['status'] == 'completed' ? Tone.success : Tone.neutral),
              ]),
              Text('${d['customer']['phone']} · ${d['address']['city']}', style: T.caption),
              const SizedBox(height: T.s8),
              for (final l in (d['lines'] as List)) Text('${l['qty']} × ${l['title']}${'${l['variant']}'.isEmpty ? '' : ' (${l['variant']})'}'),
              const SizedBox(height: T.s4),
              Text('${rupees(d['subtotal_paise'] as num)} · ${d['payment_method'] == 'cod' ? 'Cash on delivery' : 'Paid online'}', style: T.bodyStrong),
              if (d['status'] == 'open') ...[
                const SizedBox(height: T.s12),
                Row(children: [
                  Expanded(child: FilledButton(onPressed: busy ? null : () => _complete(d), child: const Text('Create order'))),
                  const SizedBox(width: T.s8),
                  IconButton(tooltip: 'Delete', onPressed: busy ? null : () => _remove(d), icon: const Icon(Icons.delete_outline_rounded)),
                ]),
              ],
            ])),
          ),
      ],
    );
  }
}

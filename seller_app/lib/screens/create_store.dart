import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';

/// Short wizard with a visible progress bar: name and address, shipping and payment, review.
class CreateStoreScreen extends StatefulWidget {
  const CreateStoreScreen(this.api, {super.key, required this.onDone, required this.onLogout});
  final Api api;
  final VoidCallback onDone, onLogout;
  @override
  State<CreateStoreScreen> createState() => _CreateState();
}

class _CreateState extends State<CreateStoreScreen> {
  int step = 0;
  final n = TextEditingController(), s = TextEditingController(), ship = TextEditingController(text: '0'), fee = TextEditingController(text: '0');
  bool cod = true, busy = false, slugTouched = false;
  String? err, slugMsg;
  bool? slugOk;

  String slugify(String x) => x.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  final slugRe = RegExp(r'^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$');

  Future<bool> checkSlug() async {
    final slug = s.text.trim().toLowerCase();
    if (n.text.trim().length < 2) { setState(() => err = 'Enter your store name (at least 2 letters).'); return false; }
    if (!slugRe.hasMatch(slug)) { setState(() => err = 'The web address needs 3 to 40 characters: a-z, 0-9 and dashes.'); return false; }
    setState(() { busy = true; err = null; });
    try {
      final r = await widget.api.call('GET', '/v1/slug-check?slug=$slug');
      if (r['available'] != true) { setState(() { busy = false; slugOk = false; err = 'That web address is taken. Try another.'; }); return false; }
      setState(() { busy = false; slugOk = true; });
      return true;
    } catch (e) { setState(() { busy = false; err = friendly(e); }); return false; }
  }

  Future<void> next() async {
    if (step == 0) { if (await checkSlug()) setState(() => step = 1); return; }
    if (step == 1) {
      if (parseRupees(ship.text) == null || parseRupees(fee.text) == null) return setState(() => err = 'Enter valid amounts in rupees.');
      return setState(() { step = 2; err = null; });
    }
    setState(() { busy = true; err = null; });
    try {
      final r = await widget.api.call('POST', '/v1/stores', {'name': n.text.trim(), 'slug': s.text.trim().toLowerCase()});
      await widget.api.call('PATCH', '/v1/stores/${r['id']}/settings', {'shipping_flat_paise': parseRupees(ship.text), 'cod_fee_paise': parseRupees(fee.text), 'cod_enabled': cod});
      widget.onDone();
    } catch (e) { setState(() { busy = false; err = friendly(e); }); }
  }

  Future<void> _acceptInvite() async {
    final code = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Join a store'),
      content: TextField(controller: code, autocorrect: false, decoration: const InputDecoration(labelText: 'Invite code', hintText: 'Paste the code you received')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Join'))]));
    if (ok != true || !mounted) return;
    setState(() { busy = true; err = null; });
    try {
      await widget.api.call('POST', '/v1/staff/accept', {'token': code.text.trim()});
      widget.onDone();
    } catch (e) { setState(() { busy = false; err = friendly(e); }); }
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Name your store', 'Shipping and payment', 'Review'];
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) setState(() { step--; err = null; }); },
      child: FormPage(
        title: 'Create your store',
        actions: [TextButton(onPressed: widget.onLogout, child: const Text('Log out'))],
        action: FilledButton(onPressed: busy ? null : next,
            child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : Text(step == 2 ? 'Create store' : 'Continue')),
        children: [
          Row(children: [for (var i = 0; i < 3; i++) Expanded(child: Container(height: 4, margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
              decoration: BoxDecoration(color: i <= step ? T.primary : T.border, borderRadius: BorderRadius.circular(2))))]),
          const SizedBox(height: T.s12),
          Text('Step ${step + 1} of 3', style: T.caption),
          const SizedBox(height: T.s4),
          Text(titles[step], style: T.title),
          const SizedBox(height: T.s20),
          if (step == 0) ...[
            TextField(controller: n, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Store name'),
                onChanged: (v) { if (!slugTouched) s.text = slugify(v); setState(() { slugOk = null; err = null; }); }),
            const SizedBox(height: T.s12),
            TextField(controller: s, autocorrect: false, decoration: InputDecoration(labelText: 'Web address', prefixText: '/s/',
                helperText: 'Letters, numbers and dashes',
                suffixIcon: slugOk == true ? const Icon(Icons.check_circle_rounded, color: T.success) : null),
                onChanged: (v) => setState(() { slugTouched = true; slugOk = null; err = null; })),
          ],
          if (step == 1) ...[
            TextField(controller: ship, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Flat shipping charge', prefixText: '₹ ', helperText: 'Use 0 for free shipping.')),
            const SizedBox(height: T.s12),
            AppCard(padding: const EdgeInsets.fromLTRB(T.s16, T.s4, T.s8, T.s4), child: SwitchListTile(contentPadding: EdgeInsets.zero, value: cod, onChanged: (v) => setState(() => cod = v),
                title: const Text('Cash on delivery', style: T.bodyStrong), subtitle: const Text('Customers can pay when the parcel arrives.', style: T.caption))),
            if (cod) ...[const SizedBox(height: T.s12), TextField(controller: fee, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Cash on delivery fee', prefixText: '₹ ', helperText: 'Optional. Added to COD orders.'))],
            const SizedBox(height: T.s16),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded, size: 18, color: T.info), const SizedBox(width: 8),
              const Expanded(child: Text('Online payments need a payment provider account. You can connect one later; until then customers use cash on delivery.', style: T.caption))]),
          ],
          if (step == 2) AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _row('Store name', n.text.trim()), _row('Web address', '/s/${s.text.trim().toLowerCase()}'),
            _row('Shipping', rupees(parseRupees(ship.text) ?? 0)), _row('Cash on delivery', cod ? 'On, fee ${rupees(parseRupees(fee.text) ?? 0)}' : 'Off'),
            const Divider(height: T.s24),
            const Text('Your store starts as a draft. Add a product, then publish it from the Store tab.', style: T.bodySmall),
          ])),
          if (step == 0) ...[const SizedBox(height: T.s20), AppCard(child: InkWell(borderRadius: BorderRadius.circular(16), onTap: _acceptInvite, child: const Padding(padding: EdgeInsets.all(T.s4), child: Row(children: [
            Icon(Icons.group_add_outlined, color: T.primary), SizedBox(width: T.s12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Joining an existing store?', style: T.bodyStrong),
              Text('Enter the invite code you received from the owner.', style: T.caption)])),
            Icon(Icons.chevron_right_rounded, color: T.muted)])))),
          ],
          if (err != null) Padding(padding: const EdgeInsets.only(top: T.s16), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline_rounded, size: 18, color: T.error), const SizedBox(width: 8), Expanded(child: Text(err!, style: T.bodySmall.copyWith(color: T.error)))])),
        ],
      ),
    );
  }

  Widget _row(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 120, child: Text(k, style: T.bodySmall)), Expanded(child: Text(v, style: T.bodyStrong))]));
}

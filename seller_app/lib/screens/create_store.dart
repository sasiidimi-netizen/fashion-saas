import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';

/// 8-step store setup wizard (spec 5.x): visible progress, inline validation with the reason,
/// slug checked on the server, and every step saved so the owner can continue later.
class CreateStoreScreen extends StatefulWidget {
  const CreateStoreScreen(this.api, {super.key, required this.onDone, required this.onLogout, this.existing});
  final Api api;
  final VoidCallback onDone, onLogout;
  final Map? existing; // a draft store to resume
  @override
  State<CreateStoreScreen> createState() => _CreateState();
}

class _CreateState extends State<CreateStoreScreen> {
  static const titles = [
    'Name your store', 'What do you sell?', 'Contact and pickup address', 'Brand appearance',
    'Shipping', 'Payments', 'Store policies', 'Preview and launch',
  ];
  int step = 0;
  String? storeId;
  final n = TextEditingController(), s = TextEditingController();
  final contactPhone = TextEditingController();
  final a1 = TextEditingController(), a2 = TextEditingController(), city = TextEditingController(), state = TextEditingController(), pin = TextEditingController(), aphone = TextEditingController();
  final tagline = TextEditingController();
  final ship = TextEditingController(text: '0'), fee = TextEditingController(text: '0');
  final policyReturns = TextEditingController(), policyShipping = TextEditingController();
  String category = '', model = '';
  String color = '#14532D';
  bool cod = true, busy = false, slugTouched = false, onlineLater = true;
  String? err, slugMsg;
  bool? slugOk;
  Map? checklist;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      storeId = '${e['id']}';
      n.text = '${e['name'] ?? ''}'; s.text = '${e['slug'] ?? ''}'; slugTouched = true; slugOk = true;
      category = '${e['business_category'] ?? ''}'; model = '${e['operating_model'] ?? ''}';
      contactPhone.text = '${e['contact_phone'] ?? ''}';
      final pa = e['pickup_address'] as Map?;
      if (pa != null) { a1.text = '${pa['line1'] ?? ''}'; a2.text = '${pa['line2'] ?? ''}'; city.text = '${pa['city'] ?? ''}'; state.text = '${pa['state'] ?? ''}'; pin.text = '${pa['pincode'] ?? ''}'; aphone.text = '${pa['phone'] ?? ''}'; }
      ship.text = _rs(e['shipping_flat_paise']); fee.text = _rs(e['cod_fee_paise']); cod = e['cod_enabled'] != false;
      policyReturns.text = '${e['policy_returns'] ?? ''}'; policyShipping.text = '${e['policy_shipping'] ?? ''}';
      step = (e['wizard_progress'] as num? ?? 1).clamp(1, 7).toInt();
      if (step == 7) _loadChecklist();
    }
  }

  String _rs(dynamic paise) { final p = int.tryParse('$paise') ?? 0; return p % 100 == 0 ? '${p ~/ 100}' : (p / 100).toStringAsFixed(2); }
  String slugify(String x) => x.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  final slugRe = RegExp(r'^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$');
  final pinRe = RegExp(r'^[1-9]\d{5}$'), phoneRe = RegExp(r'^[6-9]\d{9}$');

  void fail(String m) => setState(() => err = m);

  Future<bool> save(Map<String, dynamic> fields, int progress) async {
    fields['wizard_progress'] = progress;
    try {
      await widget.api.call('PATCH', '/v1/stores/$storeId/settings', fields);
      return true;
    } catch (e) { setState(() { busy = false; err = friendly(e); }); return false; }
  }

  Future<void> _loadChecklist() async {
    try { final j = await widget.api.call('GET', '/v1/stores/$storeId/launch-checklist'); if (mounted) setState(() => checklist = j); }
    catch (_) {}
  }

  Future<void> next() async {
    setState(() { busy = true; err = null; });
    switch (step) {
      case 0:
        final name = n.text.trim(), slug = s.text.trim().toLowerCase();
        if (name.length < 2) { busy = false; return fail('Your store name is shown to customers. Use at least 2 letters.'); }
        if (!slugRe.hasMatch(slug)) { busy = false; return fail('The web address is part of every link you share. Use 3 to 40 characters: a-z, 0-9 and dashes.'); }
        if (storeId == null) {
          try {
            final chk = await widget.api.call('GET', '/v1/slug-check?slug=$slug');
            if (chk['available'] != true) { busy = false; slugOk = false; return fail('That web address is taken. Try another.'); }
            final r = await widget.api.call('POST', '/v1/stores', {'name': name, 'slug': slug});
            storeId = '${r['id']}';
          } catch (e) { busy = false; return fail(friendly(e)); }
        }
        if (!await save({}, 1)) return;
      case 1:
        if (category.isEmpty) { busy = false; return fail('Pick a category. It sets up the right product fields for your store.'); }
        if (model.isEmpty) { busy = false; return fail('Tell us how you fulfil orders so stock and delivery times behave correctly.'); }
        if (!await save({'business_category': category, 'operating_model': model}, 2)) return;
      case 2:
        if (!phoneRe.hasMatch(contactPhone.text.trim())) { busy = false; return fail('Customers and delivery partners use this number to reach you. Enter a 10-digit mobile number.'); }
        if (a1.text.trim().length < 3 || city.text.trim().length < 2 || state.text.trim().length < 2) { busy = false; return fail('Couriers pick up parcels from this address, so it needs a street, city and state.'); }
        if (!pinRe.hasMatch(pin.text.trim())) { busy = false; return fail('Enter a 6-digit PIN code. Couriers use it to check serviceability.'); }
        if (!phoneRe.hasMatch(aphone.text.trim())) { busy = false; return fail('The pickup contact needs a 10-digit mobile number.'); }
        if (!await save({'contact_phone': contactPhone.text.trim(), 'pickup_confirmed': true, 'pickup_address': {
          'line1': a1.text.trim(), 'line2': a2.text.trim(), 'city': city.text.trim(), 'state': state.text.trim(), 'pincode': pin.text.trim(), 'phone': aphone.text.trim()}}, 3)) return;
      case 3:
        if (!await save({}, 4)) return;
        try { await widget.api.call('PATCH', '/v1/stores/$storeId/branding', {'tagline': tagline.text.trim(), 'brand_color': color}); }
        catch (e) { busy = false; return fail(friendly(e)); }
      case 4:
        if (parseRupees(ship.text) == null) { busy = false; return fail('Enter a valid amount in rupees. Use 0 for free shipping.'); }
        if (!await save({'shipping_flat_paise': parseRupees(ship.text)}, 5)) return;
      case 5:
        if (cod && parseRupees(fee.text) == null) { busy = false; return fail('Enter a valid COD fee in rupees, or 0 for none.'); }
        if (!cod && onlineLater == false) { busy = false; return fail('Choose at least one way for customers to pay.'); }
        if (!await save({'cod_enabled': cod, 'cod_fee_paise': parseRupees(fee.text)}, 6)) return;
      case 6:
        if (policyReturns.text.trim().length < 10) { busy = false; return fail('Shoppers check the return policy before buying. One clear sentence is enough, for example: 7-day returns on unworn items.'); }
        if (!await save({'policy_returns': policyReturns.text.trim(), 'policy_shipping': policyShipping.text.trim()}, 7)) return;
        await _loadChecklist();
      case 7:
        setState(() => busy = false);
        return _finish();
    }
    setState(() { busy = false; step++; err = null; });
  }

  Future<void> _finish() async {
    final remaining = (checklist?['remaining'] as List?) ?? [];
    if (remaining.isEmpty) {
      try { await widget.api.call('PATCH', '/v1/stores/$storeId/settings', {'status': 'published', 'wizard_progress': 8}); }
      catch (e) { return fail(friendly(e)); }
    } else {
      try { await widget.api.call('PATCH', '/v1/stores/$storeId/settings', {'wizard_progress': 8}); }
      catch (_) {}
    }
    widget.onDone();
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
    return PopScope(
      canPop: step <= (widget.existing == null ? 0 : 1),
      onPopInvokedWithResult: (didPop, _) { if (!didPop) setState(() { step--; err = null; }); },
      child: FormPage(
        title: widget.existing == null ? 'Set up your store' : 'Finish setting up ${n.text}',
        actions: [TextButton(onPressed: widget.onLogout, child: const Text('Log out'))],
        action: FilledButton(onPressed: busy ? null : next,
            child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.signalInk)) : Text(step == 7 ? 'Finish' : 'Save and continue')),
        children: [
          Row(children: [for (var i = 0; i < 8; i++) Expanded(child: Container(height: 4, margin: EdgeInsets.only(right: i < 7 ? 4 : 0),
              decoration: BoxDecoration(color: i <= step ? T.signal : T.surfaceSoft, borderRadius: BorderRadius.circular(2))))]),
          const SizedBox(height: T.s12),
          Text('Step ${step + 1} of 8 · saved as you go', style: T.caption),
          const SizedBox(height: T.s4),
          Text(titles[step], style: T.title),
          const SizedBox(height: T.s20),
          if (step == 0) ...[
            TextField(controller: n, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Store name', helperText: 'Shown to customers on your storefront.'),
                onChanged: (v) { if (!slugTouched) s.text = slugify(v); setState(() { slugOk = null; err = null; }); }),
            const SizedBox(height: T.s12),
            TextField(controller: s, autocorrect: false, enabled: storeId == null, decoration: InputDecoration(labelText: 'Web address', prefixText: '/s/',
                helperText: 'Checked on the server. It is only reserved once the store is created.',
                suffixIcon: slugOk == true ? const Icon(Icons.check_circle_rounded, color: T.success) : null),
                onChanged: (v) => setState(() { slugTouched = true; slugOk = null; err = null; })),
            const SizedBox(height: T.s20),
            AppCard(child: InkWell(borderRadius: BorderRadius.circular(16), onTap: _acceptInvite, child: const Padding(padding: EdgeInsets.all(T.s4), child: Row(children: [
              Icon(Icons.group_add_outlined, color: T.primary), SizedBox(width: T.s12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Joining an existing store?', style: T.bodyStrong),
                Text('Enter the invite code you received from the owner.', style: T.caption)])),
              Icon(Icons.chevron_right_rounded, color: T.muted)])))),
          ],
          if (step == 1) ...[
            const Text('Category', style: T.bodyStrong), const SizedBox(height: T.s8),
            Wrap(spacing: T.s8, children: [('fashion', 'Fashion and apparel'), ('boutique', 'Boutique'), ('handmade', 'Handmade / custom'), ('other', 'Other retail')]
                .map((x) => ChoiceChip(label: Text(x.$2), selected: category == x.$1, onSelected: (_) => setState(() => category = x.$1))).toList()),
            const SizedBox(height: T.s20),
            const Text('How do you fulfil orders?', style: T.bodyStrong), const SizedBox(height: T.s8),
            Wrap(spacing: T.s8, children: [('ready_stock', 'Ready stock'), ('made_to_order', 'Made to order'), ('both', 'Both')]
                .map((x) => ChoiceChip(label: Text(x.$2), selected: model == x.$1, onSelected: (_) => setState(() => model = x.$1))).toList()),
          ],
          if (step == 2) ...[
            TextField(controller: contactPhone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Business mobile number', helperText: 'Customers see this on your storefront.')),
            const SizedBox(height: T.s20),
            const Text('Pickup address', style: T.bodyStrong), const SizedBox(height: T.s4),
            const Text('Couriers collect parcels from here.', style: T.caption), const SizedBox(height: T.s12),
            TextField(controller: a1, decoration: const InputDecoration(labelText: 'Street / building')),
            const SizedBox(height: T.s12),
            TextField(controller: a2, decoration: const InputDecoration(labelText: 'Area / landmark (optional)')),
            const SizedBox(height: T.s12),
            Row(children: [Expanded(child: TextField(controller: city, decoration: const InputDecoration(labelText: 'City'))), const SizedBox(width: T.s12), Expanded(child: TextField(controller: state, decoration: const InputDecoration(labelText: 'State')))]),
            const SizedBox(height: T.s12),
            Row(children: [Expanded(child: TextField(controller: pin, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'PIN code'))), const SizedBox(width: T.s12), Expanded(child: TextField(controller: aphone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Pickup phone')))]),
          ],
          if (step == 3) ...[
            TextField(controller: tagline, maxLength: 140, decoration: const InputDecoration(labelText: 'Tagline (optional)', helperText: 'One line under your store name.')),
            const SizedBox(height: T.s8),
            const Text('Brand colour', style: T.bodyStrong), const SizedBox(height: T.s8),
            Wrap(spacing: T.s8, children: ['#14532D', '#7C2D12', '#1E3A8A', '#9D174D', '#374151', '#B45309'].map((c) => GestureDetector(
              onTap: () => setState(() => color = c),
              child: Container(width: 44, height: 44, decoration: BoxDecoration(color: Color(int.parse('FF${c.substring(1)}', radix: 16)), shape: BoxShape.circle,
                  border: Border.all(color: color == c ? T.primary : T.border, width: color == c ? 3 : 1)),
                  child: color == c ? const Icon(Icons.check_rounded, color: Colors.white) : null))).toList()),
            const SizedBox(height: T.s16),
            const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 18, color: T.info), SizedBox(width: 8),
              Expanded(child: Text('You can add your logo and cover photo any time from More → Storefront.', style: T.caption))]),
          ],
          if (step == 4) ...[
            TextField(controller: ship, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Flat shipping charge', prefixText: '₹ ', helperText: 'Charged on every order. Use 0 for free shipping.')),
            const SizedBox(height: T.s16),
            const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 18, color: T.info), SizedBox(width: 8),
              Expanded(child: Text('Courier booking needs a courier account and is not connected yet. You ship with your own courier until then.', style: T.caption))]),
          ],
          if (step == 5) ...[
            AppCard(padding: const EdgeInsets.fromLTRB(T.s16, T.s4, T.s8, T.s4), child: SwitchListTile(contentPadding: EdgeInsets.zero, value: cod, onChanged: (v) => setState(() => cod = v),
                title: const Text('Cash on delivery', style: T.bodyStrong), subtitle: const Text('Customers pay when the parcel arrives.', style: T.caption))),
            if (cod) ...[const SizedBox(height: T.s12), TextField(controller: fee, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Cash on delivery fee', prefixText: '₹ ', helperText: 'Optional. Added to COD orders.'))],
            const SizedBox(height: T.s16),
            AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Online payments (UPI and cards)', style: T.bodyStrong), const SizedBox(height: T.s4),
              const Text('Connect later. Until a payment provider account is connected, checkout is cash on delivery only. We will not ask for card details.', style: T.bodySmall),
              const SizedBox(height: T.s8),
              OutlinedButton(onPressed: () => setState(() => onlineLater = true), child: const Text('Connect later')),
            ])),
          ],
          if (step == 6) ...[
            TextField(controller: policyReturns, maxLines: 3, decoration: const InputDecoration(labelText: 'Return and exchange policy', helperText: 'Shown on every product page. Example: 7-day returns on unworn items with tags.')),
            const SizedBox(height: T.s12),
            TextField(controller: policyShipping, maxLines: 3, decoration: const InputDecoration(labelText: 'Shipping policy (optional)', helperText: 'Example: Dispatched in 2 days, delivered in 5-7 days.')),
          ],
          if (step == 7) ...[
            AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _row('Store', n.text.trim()), _row('Address', '/s/${s.text.trim().toLowerCase()}'),
              _row('Category', category), _row('Shipping', '₹${ship.text.trim().isEmpty ? '0' : ship.text.trim()} flat'),
              _row('Payments', cod ? 'Cash on delivery${parseRupees(fee.text) != null && (parseRupees(fee.text) ?? 0) > 0 ? ', fee ₹${fee.text.trim()}' : ''}' : 'Online only (connect later)'),
            ])),
            const SizedBox(height: T.s12),
            if (checklist == null) const Center(child: CircularProgressIndicator(color: T.primary))
            else ...[
              const Text('Launch checklist', style: T.bodyStrong), const SizedBox(height: T.s8),
              AppCard(padding: EdgeInsets.zero, child: Column(children: [
                for (final it in (checklist!['items'] as List).cast<Map>()) ...[
                  ListTile(dense: true,
                    leading: Icon(it['done'] == true ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: it['done'] == true ? T.success : T.muted, size: 20),
                    title: Text('${it['label']}', style: T.bodySmall)),
                ],
              ])),
              if ((checklist!['remaining'] as List).isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: T.s12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: T.info), const SizedBox(width: 8),
                  const Expanded(child: Text('Finish these from the app and publish from the Store tab when you are ready. Your progress is saved.', style: T.caption))]))
              else
                const Padding(padding: EdgeInsets.only(top: T.s12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.check_circle_outline_rounded, size: 18, color: T.success), SizedBox(width: 8),
                  Expanded(child: Text('Everything is ready. Finishing now publishes your store.', style: T.caption))])),
            ],
          ],
          if (err != null) Padding(padding: const EdgeInsets.only(top: T.s16), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline_rounded, size: 18, color: T.error), const SizedBox(width: 8), Expanded(child: Text(err!, style: T.bodySmall.copyWith(color: T.error)))])),
        ],
      ),
    );
  }

  Widget _row(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 110, child: Text(k, style: T.bodySmall)), Expanded(child: Text(v.isEmpty ? '—' : v, style: T.bodyStrong))]));
}

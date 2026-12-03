import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';
import 'more.dart' show SettingsScreen;
import 'branding.dart';
import 'returns.dart';
import 'team.dart';
import 'notifications.dart';
import 'subscription.dart';

String rs(dynamic paise) { final p = int.tryParse('$paise') ?? 0; return p % 100 == 0 ? '${p ~/ 100}' : (p / 100).toStringAsFixed(2); }

class SettingsHubScreen extends StatelessWidget {
  const SettingsHubScreen(this.ctx, {super.key});
  final Ctx ctx;

  Widget _item(IconData icon, String title, String sub, VoidCallback onTap) => InkWell(onTap: onTap, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: T.s16, vertical: T.s12),
        child: Row(children: [
          Icon(icon, size: 20, color: T.primary), const SizedBox(width: T.s12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.bodyStrong), Text(sub, style: T.caption)])),
          const Icon(Icons.chevron_right_rounded, color: T.muted),
        ])));

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          _item(Icons.storefront_outlined, 'Store profile', 'Name, category and contact phone', () => go(StoreProfileScreen(ctx))), const Divider(height: 1),
          _item(Icons.local_shipping_outlined, 'Checkout, shipping and payments', 'Shipping charge, cash on delivery', () => go(SettingsScreen(ctx))), const Divider(height: 1),
          _item(Icons.receipt_long_outlined, 'Tax and invoices', 'GSTIN, invoice prefix, tax rate', () => go(TaxScreen(ctx))), const Divider(height: 1),
          _item(Icons.language_rounded, 'Domains', 'Your own web address', () => go(DomainsScreen(ctx))), const Divider(height: 1),
          _item(Icons.cable_rounded, 'Integrations', 'Payments, courier, SMS, WhatsApp, storage', () => go(IntegrationsScreen(ctx))),
        ])),
        const SectionTitle('Storefront and team'),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          _item(Icons.palette_outlined, 'Appearance and legal pages', 'Logo, colour, policies, size guide', () => go(BrandingScreen(ctx))), const Divider(height: 1),
          _item(Icons.assignment_return_outlined, 'Return and exchange policy', 'Windows, conditions, shipping', () => go(ReturnsScreen(ctx))), const Divider(height: 1),
          _item(Icons.notifications_outlined, 'Notification preferences', 'Which alerts each person gets', () => go(NotificationsScreen(ctx))), const Divider(height: 1),
          _item(Icons.group_outlined, 'Staff and permissions', 'Invites and roles', () => go(TeamScreen(ctx))), const Divider(height: 1),
          _item(Icons.workspace_premium_outlined, 'Subscription', 'Plan and invoices', () => go(SubscriptionScreen(ctx))),
        ])),
        const SectionTitle('Your account'),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          _item(Icons.lock_outline_rounded, 'Account and security', 'Profile, sessions, password', () => go(AccountScreen(ctx))), const Divider(height: 1),
          _item(Icons.privacy_tip_outlined, 'Privacy and data export', 'Download your store data', () => go(PrivacyScreen(ctx))),
        ])),
      ]),
    );
  }
}

class StoreProfileScreen extends StatefulWidget {
  const StoreProfileScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<StoreProfileScreen> createState() => _StoreProfileState();
}

class _StoreProfileState extends State<StoreProfileScreen> {
  Map? s; String? err; bool busy = false;
  final name = TextEditingController(), phone = TextEditingController();
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await widget.ctx.api.call('GET', '${widget.ctx.base}/settings');
      if (mounted) setState(() { s = j['settings']; name.text = '${s!['name']}'; phone.text = '${s!['contact_phone'] ?? ''}'; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  @override
  Widget build(BuildContext context) => FormPage(title: 'Store profile',
    action: FilledButton(onPressed: busy || s == null ? null : () async {
      setState(() { busy = true; err = null; });
      final body = <String, dynamic>{'name': name.text.trim()};
      if (phone.text.trim().isNotEmpty) body['contact_phone'] = phone.text.trim();
      final r = await guard(context, () => widget.ctx.api.call('PATCH', '${widget.ctx.base}/settings', body));
      if (!mounted) return; setState(() => busy = false);
      if (r != null) { await widget.ctx.reload(); if (mounted) { toast(context, 'Saved'); Navigator.pop(context); } }
    }, child: const Text('Save')),
    children: [
      if (s == null && err == null) const ListSkeleton(),
      if (err != null && s == null) ErrorState(err!, onRetry: load),
      if (s != null) ...[
        const SizedBox(height: T.s8),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Store name')),
        const SizedBox(height: T.s16),
        Text('Store address: ${s!['slug']}.fashion-saas.app', style: T.bodySmall),
        const SizedBox(height: T.s16),
        Text('Category: ${'${s!['business_category']}'.isEmpty ? 'not set' : s!['business_category']}', style: T.bodySmall),
        const SizedBox(height: T.s16),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Contact phone', helperText: 'Shown on invoices and your storefront.')),
      ],
    ]);
}

class TaxScreen extends StatefulWidget {
  const TaxScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<TaxScreen> createState() => _TaxState();
}

class _TaxState extends State<TaxScreen> {
  Map? s; String? err;
  final gstin = TextEditingController(), prefix = TextEditingController(), tax = TextEditingController();
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await widget.ctx.api.call('GET', '${widget.ctx.base}/settings');
      if (mounted) setState(() { s = j['settings']; gstin.text = '${s!['gstin'] ?? ''}'; prefix.text = '${s!['invoice_prefix'] ?? 'INV'}'; tax.text = '${s!['tax_pct'] ?? 0}'; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  @override
  Widget build(BuildContext context) => FormPage(title: 'Tax and invoices',
    action: FilledButton(onPressed: s == null ? null : () async {
      final t = double.tryParse(tax.text.trim());
      if (t == null || t < 0 || t > 100) { setState(() => err = 'Tax must be a percentage between 0 and 100.'); return; }
      final body = <String, dynamic>{'invoice_prefix': prefix.text.trim(), 'tax_pct': t, 'gstin': gstin.text.trim().isEmpty ? null : gstin.text.trim().toUpperCase()};
      final r = await guard(context, () => widget.ctx.api.call('PATCH', '${widget.ctx.base}/settings', body));
      if (r != null && mounted) { toast(context, 'Saved'); Navigator.pop(context); }
    }, child: const Text('Save')),
    children: [
      if (s == null && err == null) const ListSkeleton(),
      if (err != null && s == null) ErrorState(err!, onRetry: load),
      if (s != null) ...[
        const SizedBox(height: T.s8),
        TextField(controller: gstin, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'GSTIN', helperText: 'Optional. 15 characters, printed on invoices.')),
        const SizedBox(height: T.s16),
        TextField(controller: prefix, decoration: const InputDecoration(labelText: 'Invoice number prefix', helperText: 'Invoices read PREFIX-order number, e.g. INV-1042.')),
        const SizedBox(height: T.s16),
        TextField(controller: tax, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Default tax rate', suffixText: '%')),
        if (err != null) Padding(padding: const EdgeInsets.only(top: T.s16), child: Text(err!, style: T.bodySmall.copyWith(color: T.error))),
      ],
    ]);
}

class DomainsScreen extends StatefulWidget {
  const DomainsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<DomainsScreen> createState() => _DomainsState();
}

class _DomainsState extends State<DomainsScreen> {
  List<Map>? rows; String? err;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final j = await widget.ctx.api.call('GET', '${widget.ctx.base}/domains'); if (mounted) setState(() { rows = (j['domains'] as List).cast<Map>(); err = null; }); }
    catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> add() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Add a domain'), content: TextField(controller: ctrl, autofocus: true, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Domain', hintText: 'shop.yourbrand.in')),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Add'))]));
    if (ok != true || ctrl.text.trim().isEmpty) return;
    final r = await guard(context, () => widget.ctx.api.call('POST', '${widget.ctx.base}/domains', {'domain': ctrl.text.trim()}));
    if (r != null) { toast(context, 'Domain added'); load(); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Domains'), actions: [IconButton(onPressed: add, icon: const Icon(Icons.add), tooltip: 'Add domain')]),
    body: rows == null
        ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
        : ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
            if (rows!.isEmpty) const EmptyState(icon: Icons.language_rounded, title: 'No custom domains', body: 'Your store works on its built-in address. Add your own domain to use it instead.')
            else AppCard(padding: EdgeInsets.zero, child: Column(children: [
              for (var i = 0; i < rows!.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  title: Text('${rows![i]['domain']}', style: T.bodyStrong),
                  subtitle: Text('${rows![i]['note']}', style: T.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                  leading: Pill('${rows![i]['status']}', tone: rows![i]['status'] == 'verified' ? Tone.success : Tone.warning),
                  trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded, color: T.error), onPressed: () async {
                    final ok = await confirmSheet(context, title: 'Remove this domain?', body: '${rows![i]['domain']} will stop pointing to your store.', confirm: 'Remove', destructive: true);
                    if (ok) { final r = await guard(context, () => widget.ctx.api.call('DELETE', '${widget.ctx.base}/domains/${rows![i]['id']}')); if (r != null) load(); }
                  }),
                ),
              ],
            ])),
            const SizedBox(height: T.s12),
            const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 18, color: T.info), SizedBox(width: 8),
              Expanded(child: Text('Custom domains are verified by the platform team while DNS automation is not connected (test mode).', style: T.caption))]),
          ]));
}

class IntegrationsScreen extends StatefulWidget {
  const IntegrationsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<IntegrationsScreen> createState() => _IntegrationsState();
}

class _IntegrationsState extends State<IntegrationsScreen> {
  List<Map>? rows; String? err;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final j = await widget.ctx.api.call('GET', '${widget.ctx.base}/integrations'); if (mounted) setState(() { rows = (j['integrations'] as List).cast<Map>(); err = null; }); }
    catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Integrations')),
    body: rows == null
        ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
        : ListView(padding: const EdgeInsets.all(T.inset), children: [
            AppCard(padding: EdgeInsets.zero, child: Column(children: [
              for (var i = 0; i < rows!.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  title: Text('${rows![i]['label']}', style: T.bodyStrong),
                  subtitle: Text('${rows![i]['note']}', style: T.caption),
                  trailing: Pill('${rows![i]['status']}'.replaceAll('_', ' '), tone: rows![i]['status'] == 'connected' ? Tone.success : (rows![i]['status'] == 'test_mode' ? Tone.info : Tone.neutral)),
                ),
              ],
            ])),
            const SizedBox(height: T.s12),
            const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 18, color: T.info), SizedBox(width: 8),
              Expanded(child: Text('Live providers (payment gateway, courier, SMS, WhatsApp) need provider accounts. Nothing here ever shows keys or secrets.', style: T.caption))]),
          ]));
}

class AccountScreen extends StatefulWidget {
  const AccountScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<AccountScreen> createState() => _AccountState();
}

class _AccountState extends State<AccountScreen> {
  Map? acct; List<Map>? sessions; String? err;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final j = await widget.ctx.api.call('GET', '/v1/account'); if (mounted) setState(() { acct = j['account']; sessions = (j['sessions'] as List).cast<Map>(); err = null; }); }
    catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> changePassword() async {
    final cur = TextEditingController(), nxt = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Change password'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: cur, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')), const SizedBox(height: 12),
        TextField(controller: nxt, obscureText: true, decoration: const InputDecoration(labelText: 'New password', helperText: 'At least 10 characters. All sessions sign out.')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Change'))]));
    if (ok != true) return;
    final r = await guard(context, () => widget.ctx.api.call('POST', '/v1/account/password', {'current': cur.text, 'next': nxt.text}));
    if (r != null && mounted) { toast(context, 'Password changed. Sign in again.'); widget.ctx.logout(); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account and security')),
    body: acct == null
        ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
        : ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
            AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${acct!['name']}'.isEmpty ? '${acct!['email']}' : '${acct!['name']}', style: T.bodyStrong), const SizedBox(height: 4),
              Text('${acct!['email']}', style: T.bodySmall),
              const SizedBox(height: T.s12),
              OutlinedButton.icon(onPressed: changePassword, icon: const Icon(Icons.key_rounded, size: 18), label: const Text('Change password')),
            ])),
            const SectionTitle('Signed-in sessions'),
            AppCard(padding: EdgeInsets.zero, child: Column(children: [
              for (var i = 0; i < (sessions ?? []).length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.smartphone_rounded, color: T.primary),
                  title: Text('Session ${i + 1}', style: T.bodyStrong),
                  subtitle: Text('Since ${'${sessions![i]['created_at']}'.substring(0, 10)}', style: T.caption),
                  trailing: (sessions!.length > 1) ? TextButton(onPressed: () async {
                    final r = await guard(context, () => widget.ctx.api.call('DELETE', '/v1/account/sessions/${sessions![i]['id']}'));
                    if (r != null) load();
                  }, child: const Text('Sign out')) : const Pill('This device', tone: Tone.success),
                ),
              ],
            ])),
          ]));
}

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<PrivacyScreen> createState() => _PrivacyState();
}

class _PrivacyState extends State<PrivacyScreen> {
  Map? exp; bool busy = false; String? err;
  Future<void> runExport() async {
    setState(() { busy = true; err = null; exp = null; });
    try { final j = await widget.ctx.api.call('GET', '${widget.ctx.base}/export'); if (mounted) setState(() { exp = j; busy = false; }); }
    catch (e) { if (mounted) setState(() { err = friendly(e); busy = false; }); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy and data')),
    body: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
      AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Export store data', style: T.bodyStrong), const SizedBox(height: 6),
        const Text('Download a full copy of your products, orders, customers and settings. Owners only.', style: T.bodySmall),
        const SizedBox(height: T.s12),
        FilledButton.icon(onPressed: busy ? null : runExport, icon: const Icon(Icons.download_rounded, size: 18), label: Text(busy ? 'Preparing...' : 'Export data')),
        if (err != null) Padding(padding: const EdgeInsets.only(top: T.s12), child: Text(err!, style: T.bodySmall.copyWith(color: T.error))),
        if (exp != null) Padding(padding: const EdgeInsets.only(top: T.s12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Export ready (${exp!['exported_at'].toString().substring(0, 10)})', style: T.bodyStrong), const SizedBox(height: 6),
          Text('${(exp!['products'] as List).length} products, ${(exp!['orders'] as List).length} orders, ${(exp!['coupons'] as List).length} discounts, ${(exp!['returns'] as List).length} returns', style: T.bodySmall),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: exp.toString())); toast(context, 'Export copied'); }, icon: const Icon(Icons.copy_rounded, size: 18), label: const Text('Copy as JSON')),
        ])),
      ])),
      const SizedBox(height: T.s12),
      AppCard(child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Customer privacy', style: T.bodyStrong), SizedBox(height: 6),
        Text('To export or erase one customer\'s data, open Customers, pick the person, and use Export or Anonymise there. Internal logs and platform secrets are never part of any export.', style: T.bodySmall),
      ])),
    ]));
}

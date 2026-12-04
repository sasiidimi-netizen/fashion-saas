import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';
import 'branding.dart';
import 'returns.dart';
import 'coupons.dart';
import 'customers.dart';
import 'analytics.dart';
import 'team.dart';
import 'notifications.dart';
import 'subscription.dart';
import 'settings_hub.dart';
import 'inventory.dart';
import 'categories.dart';
import 'help.dart';
import 'pages.dart';
import 'reviews.dart';
import 'abandoned.dart';
import 'drafts.dart';
import 'menus.dart';

class MoreTab extends StatelessWidget {
  const MoreTab(this.ctx, {super.key});
  final Ctx ctx;

  Widget _item(IconData icon, String title, String sub, {VoidCallback? onTap, bool enabled = true}) => InkWell(onTap: enabled ? onTap : null, child: Opacity(opacity: enabled ? 1 : 0.55, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: T.s16, vertical: T.s12),
        child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: T.surfaceSoft, borderRadius: BorderRadius.circular(T.rChip)), child: Icon(icon, size: 20, color: T.ink)),
          const SizedBox(width: T.s12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.bodyStrong), Text(sub, style: T.caption)])),
          if (enabled) const Icon(Icons.chevron_right_rounded, color: T.muted),
        ]))));

  Widget _group(String title, List<Widget> items) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: T.s24, bottom: T.s8), child: Text(title.toUpperCase(), style: T.overline)),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (var i = 0; i < items.length; i++) ...[if (i > 0) const Divider(), items[i]],
        ])),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('More', style: T.title), toolbarHeight: 60),
        body: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
          AppCard(child: Row(children: [
            Container(width: 48, height: 48, alignment: Alignment.center, decoration: const BoxDecoration(color: T.ink, shape: BoxShape.circle),
                child: Text(('${ctx.store['name']}'.trim().isEmpty ? 'S' : '${ctx.store['name']}'.trim()[0]).toUpperCase(),
                    style: const TextStyle(fontFamily: T.family, fontSize: 18, fontWeight: FontWeight.w700, color: T.surface))),
            const SizedBox(width: T.s12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${ctx.store['name']}', style: T.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(ctx.publicUrl.replaceFirst('https://', ''), style: T.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
            ])),
            Pill(ctx.published ? 'Live' : (ctx.paused ? 'Paused' : 'Draft'), tone: ctx.published ? Tone.success : Tone.warning),
          ])),
          _group('Store', [
            _item(Icons.palette_outlined, 'Storefront', 'Logo, cover photo, colour, contact, policies, size guide', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BrandingScreen(ctx)))),
            _item(Icons.article_outlined, 'Pages', 'Your own content pages', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PagesScreen(ctx)))),
            _item(Icons.star_outline_rounded, 'Reviews', 'Approve what shoppers say about products', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReviewsScreen(ctx)))),
            _item(Icons.edit_note_rounded, 'Draft orders', 'Create orders for phone and chat sales', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DraftsScreen(ctx)))),
            _item(Icons.shopping_cart_checkout_rounded, 'Abandoned checkouts', 'Shoppers who left before ordering', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AbandonedScreen(ctx)))),
            _item(Icons.link_rounded, 'Menus', 'Header and footer links', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MenusScreen(ctx)))),
            _item(Icons.local_shipping_outlined, 'Shipping and payments', 'Shipping charge and cash on delivery', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(ctx)))),
            _item(Icons.workspace_premium_outlined, 'Subscription', 'Plan, billing history and invoices', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SubscriptionScreen(ctx)))),
          ]),
          _group('Catalogue', [
            _item(Icons.inventory_2_outlined, 'Inventory', 'Stock levels, adjustments and history', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => InventoryScreen(ctx)))),
            _item(Icons.category_outlined, 'Categories', 'Organise products, one level of nesting', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CategoriesScreen(ctx)))),
            _item(Icons.collections_bookmark_outlined, 'Collections', 'Curated sets with schedules', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CollectionsScreen(ctx)))),
            _item(Icons.local_offer_outlined, 'Discounts', 'Codes, automatic discounts and usage', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CouponsScreen(ctx)))),
          ]),
          _group('Selling', [
            _item(Icons.assignment_return_outlined, 'Returns and exchanges', 'Requests, refunds and exchange stock', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReturnsScreen(ctx)))),
            _item(Icons.people_outline_rounded, 'Customers', 'People who ordered, notes and messages', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomersScreen(ctx)))),
            _item(Icons.bar_chart_rounded, 'Analytics', 'Sales, products, customers and to-dos', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnalyticsScreen(ctx)))),
            _item(Icons.notifications_outlined, 'Notifications', 'Alerts, preferences and message templates', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationsScreen(ctx)))),
          ]),
          _group('Workspace', [
            _item(Icons.group_outlined, 'Team', 'Invite people, roles and access', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TeamScreen(ctx)))),
            _item(Icons.settings_outlined, 'Settings', 'Profile, checkout, tax, domains, integrations, privacy', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsHubScreen(ctx)))),
            _item(Icons.help_outline_rounded, 'Help and support', 'Guides, tickets and problem reports', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HelpScreen(ctx)))),
          ]),
          const SectionTitle('Account'),
          AppCard(padding: EdgeInsets.zero, child: _item(Icons.logout_rounded, 'Log out', 'Sign out of this device', onTap: () async {
            final ok = await confirmSheet(context, title: 'Log out?', body: 'You will need to sign in again to manage your store.', confirm: 'Log out', cancel: 'Stay signed in');
            if (ok) ctx.logout();
          })),
          const SizedBox(height: T.s24),
          const Center(child: Text('Seller app 1.6.0  ·  Pro plan', style: T.caption)),
        ]),
      );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<SettingsScreen> createState() => _SettingsState();
}

String _rs(dynamic paise) { final p = int.tryParse('$paise') ?? 0; return p % 100 == 0 ? '${p ~/ 100}' : (p / 100).toStringAsFixed(2); }

class _SettingsState extends State<SettingsScreen> {
  late final ship = TextEditingController(text: _rs(widget.ctx.store['shipping_flat_paise']));
  late final fee = TextEditingController(text: _rs(widget.ctx.store['cod_fee_paise']));
  late bool cod = widget.ctx.store['cod_enabled'] != false;
  final pins = TextEditingController();
  bool busy = false;
  String? err;

  @override
  void initState() {
    super.initState();
    widget.ctx.api.call('GET', '${widget.ctx.base}/settings').then((j) {
      final list = (j?['settings']?['serviceable_pincodes'] as List?) ?? const [];
      if (mounted) setState(() => pins.text = list.join(', '));
    });
  }

  Future<void> save() async {
    final s = parseRupees(ship.text), f = parseRupees(fee.text);
    if (s == null || f == null) return setState(() => err = 'Enter valid amounts in rupees.');
    setState(() { busy = true; err = null; });
    final pinList = pins.text.split(RegExp(r'[,\s]+')).where((x) => x.isNotEmpty).toList();
    if (pinList.any((x) => !RegExp(r'^[1-9]\d{2,5}$').hasMatch(x))) return setState(() => err = 'PIN codes must be 3 to 6 digits each (for example 673 or 673121).');
    final r = await guard(context, () => widget.ctx.api.call('PATCH', '${widget.ctx.base}/settings', {'shipping_flat_paise': s, 'cod_fee_paise': f, 'cod_enabled': cod, 'serviceable_pincodes': pinList}));
    if (!mounted) return;
    setState(() => busy = false);
    if (r != null) { await widget.ctx.reload(); if (mounted) { toast(context, 'Saved'); Navigator.pop(context); } }
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: 'Shipping and payments',
        action: FilledButton(onPressed: busy ? null : save, child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.signalInk)) : const Text('Save')),
        children: [
          const SizedBox(height: T.s8),
          TextField(controller: ship, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Flat shipping charge', prefixText: '₹ ', helperText: 'Use 0 for free shipping.')),
          const SizedBox(height: T.s16),
          AppCard(padding: const EdgeInsets.fromLTRB(T.s16, T.s4, T.s8, T.s4), child: SwitchListTile(contentPadding: EdgeInsets.zero, value: cod, onChanged: (v) => setState(() => cod = v),
              title: const Text('Cash on delivery', style: T.bodyStrong), subtitle: const Text('Customers pay when the parcel arrives.', style: T.caption))),
          if (cod) ...[const SizedBox(height: T.s12), TextField(controller: fee, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Cash on delivery fee', prefixText: '₹ ', helperText: 'Optional. Added to COD orders.'))],
          const SizedBox(height: T.s16),
          TextField(controller: pins, decoration: const InputDecoration(labelText: 'Deliver only to these PIN codes (optional)', hintText: '673, 673121', helperText: 'Comma separated PIN codes or prefixes. Customers see a delivery check on each product, and orders outside the list are refused. Leave blank to deliver everywhere.')),
          const SizedBox(height: T.s20),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.info_outline_rounded, size: 18, color: T.info), const SizedBox(width: 8),
            const Expanded(child: Text('Online payments and courier booking need provider accounts and are not connected yet.', style: T.caption))]),
          if (err != null) Padding(padding: const EdgeInsets.only(top: T.s16), child: Text(err!, style: T.bodySmall.copyWith(color: T.error))),
        ],
      );
}

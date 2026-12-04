import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'create_store.dart';
import 'lite2.dart';

/// First screen for a brand new account: pick the Lite plan (WhatsApp orders) or the Pro plan (full store).
class ChooseModeScreen extends StatefulWidget {
  const ChooseModeScreen(this.api, {super.key, required this.onDone, required this.onLogout});
  final Api api;
  final VoidCallback onDone, onLogout;
  @override
  State<ChooseModeScreen> createState() => _ChooseState();
}

class _ChooseState extends State<ChooseModeScreen> {
  String? mode;
  @override
  Widget build(BuildContext context) {
    if (mode == 'full') return CreateStoreScreen(widget.api, onDone: widget.onDone, onLogout: widget.onLogout);
    if (mode == 'lite') return LiteSetupScreen(widget.api, onDone: widget.onDone, onBack: () => setState(() => mode = null));
    Widget card(String key, String title, String price, String body, IconData icon) => AppCard(
          onTap: () => setState(() => mode = key),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 44, height: 44, decoration: const BoxDecoration(color: T.surfaceSoft, shape: BoxShape.circle), child: Icon(icon, color: T.ink)),
            const SizedBox(width: T.s16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: T.section), const SizedBox(height: 2),
              Text(price, style: T.bodySmall.copyWith(color: T.success, fontWeight: FontWeight.w600)),
              const SizedBox(height: T.s8), Text(body, style: T.bodySmall),
            ])),
          ]));
    return Scaffold(
      appBar: AppBar(title: const Text('Start your store'), actions: [TextButton(onPressed: widget.onLogout, child: const Text('Log out'))]),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(T.inset), children: [
        const Text('Choose your plan', style: T.section), const SizedBox(height: T.s16),
        card('lite', 'Light', 'WhatsApp Order  ·  Rs 59 per month, 7 days free', 'Add products, share one link. Customers send their order to your WhatsApp. No checkout, no payments to set up.', Icons.chat_rounded),
        const SizedBox(height: T.s12),
        card('full', 'Pro', 'Pro plan, price to be announced', 'The complete online store: cart, checkout, payments, delivery, coupons, returns, reports and more.', Icons.storefront_rounded),
      ])),
    );
  }
}

/// Setup: store name, WhatsApp number, optional logo.
class LiteSetupScreen extends StatefulWidget {
  const LiteSetupScreen(this.api, {super.key, required this.onDone, required this.onBack});
  final Api api;
  final VoidCallback onDone, onBack;
  @override
  State<LiteSetupScreen> createState() => _SetupState();
}

class _SetupState extends State<LiteSetupScreen> {
  final name = TextEditingController(), wa = TextEditingController();
  Uint8List? logo;
  int colorIx = 0;
  bool busy = false;
  String? err;

  Future<void> pickLogo() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, imageQuality: 85);
      if (f != null) { final b = await f.readAsBytes(); setState(() => logo = b); }
    } catch (e) { if (mounted) toast(context, friendly(e)); }
  }

  Future<void> go() async {
    final n = name.text.trim(), p = wa.text.replaceAll(RegExp(r'\D'), '');
    if (n.length < 2) return setState(() => err = 'Enter your store name (at least 2 letters).');
    final ten = p.length > 10 ? p.substring(p.length - 10) : p;
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(ten)) return setState(() => err = 'Enter your 10-digit WhatsApp number.');
    setState(() { busy = true; err = null; });
    try {
      final s = await widget.api.call('POST', '/v1/lite/stores', {'name': n, 'whatsapp': ten}) as Map;
      try { await widget.api.call('PATCH', '/v1/stores/${s['id']}/lite/settings', {'brand_color': hexOf(swatchesAll[colorIx])}); } catch (_) {}
      if (logo != null) {
        try { await widget.api.upload('/v1/stores/${s['id']}/brand-image?kind=logo', logo!, 'image/jpeg'); } catch (_) {}
      }
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => LiteWizard(widget.api, '${s['id']}', '${s['slug']}', finish: () { Navigator.of(context).popUntil((r) => r.isFirst); widget.onDone(); })));
    } catch (e) { setState(() { busy = false; err = friendly(e); }); }
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: 'Step 1 of 5: Your store',
        actions: [TextButton(onPressed: busy ? null : widget.onBack, child: const Text('Back'))],
        action: FilledButton(onPressed: busy ? null : go, child: Text(busy ? 'Creating...' : 'Create my store')),
        children: [
          const SizedBox(height: T.s8),
          TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Store name')),
          const SizedBox(height: T.s16),
          TextField(controller: wa, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'WhatsApp number', prefixText: '+91 ', helperText: 'Customers send their orders to this number')),
          const SizedBox(height: T.s20),
          Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(40), child: Container(width: 72, height: 72, color: T.surfaceSoft,
                child: logo == null ? const Icon(Icons.image_outlined, color: T.muted) : Image.memory(logo!, fit: BoxFit.cover))),
            const SizedBox(width: T.s16),
            OutlinedButton(onPressed: busy ? null : pickLogo, child: Text(logo == null ? 'Add logo (optional)' : 'Change logo')),
          ]),
          const SizedBox(height: T.s20), const Text('Brand colour', style: T.label), const SizedBox(height: T.s8),
          Wrap(spacing: 10, runSpacing: 10, children: [for (var i = 0; i < swatchesAll.length; i++) GestureDetector(onTap: () => setState(() => colorIx = i), child: Container(width: 36, height: 36, decoration: BoxDecoration(color: Color(swatchesAll[i]), shape: BoxShape.circle, border: Border.all(color: colorIx == i ? T.ink : Colors.transparent, width: 3)), child: colorIx == i ? const Icon(Icons.check, color: Colors.white, size: 18) : null))]),
          if (err != null) Padding(padding: const EdgeInsets.only(top: T.s16), child: Text(err!, style: const TextStyle(color: T.error))),
          const SizedBox(height: T.s16),
          const Text('7 days free, then Rs 59 per month.', style: T.bodySmall),
        ],
      );
}

/// The whole Lite app: Products, Share, Account.
class LiteShell extends StatefulWidget {
  const LiteShell(this.api, this.store, {super.key, required this.logout, required this.reload});
  final Api api;
  final Map store;
  final Future<void> Function() logout, reload;
  @override
  State<LiteShell> createState() => _LiteShellState();
}

class _LiteShellState extends State<LiteShell> {
  int tab = 0, newOrders = 0;
  Map? ov;
  String? loadErr;
  String get base => '/v1/stores/${widget.store['id']}';

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final j = await widget.api.call('GET', '$base/lite') as Map;
      if (mounted) setState(() { ov = j; loadErr = null; });
    } catch (e) { if (mounted) setState(() => loadErr = friendly(e)); }
  }

  String get url => '${widget.api.baseUrl}/s/${(ov!['store'] as Map)['slug']}';

  Future<void> push(Widget w) async { await Navigator.push(context, MaterialPageRoute(builder: (_) => w)); load(); }

  /// 0 home, 1 orders, 2 products, 3 more; 3 to 6 below open a screen.
  void go(int t, [String? sub]) {
    if (t == 4) { push(LiteDesign(widget.api, base)); }
    else if (t == 5) { push(LiteSettings(widget.api, base, section: sub == 'payments' ? 'payments' : sub == 'zones' ? 'zones' : sub == 'hours' ? 'hours' : null)); }
    else if (t == 3) { setState(() => tab = 3); }
    else { setState(() => tab = t); }
  }

  void more(String k) {
    switch (k) {
      case 'customers': push(LiteCustomers(widget.api, base)); break;
      case 'design': push(LiteDesign(widget.api, base)); break;
      case 'settings': push(LiteSettingsHub(widget.api, base, account: () => more('account'), logout: widget.logout)); break;
      case 'share': push(Scaffold(appBar: AppBar(title: const Text('Share store')), body: LiteShare(url, ov!))); break;
      case 'account': push(Scaffold(appBar: AppBar(title: const Text('Plan and payment')), body: LiteAccount(widget.api, base, ov!, load, widget.logout))); break;
    }
  }

  Map? dash;
  Future<void> loadDash() async {
    try { final j = await widget.api.call('GET', '$base/lite/dashboard') as Map; if (mounted) setState(() => dash = j); } catch (_) {}
  }

  String get _greet { final h = DateTime.now().hour; return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening'; }

  Widget _topBar(Map o) {
    final name = '${(o['store'] as Map)['name']}';
    final list = (dash?['checklist'] as List?) ?? [];
    final req = list.where((c) => c['optional'] != true).toList();
    final done = req.where((c) => c['done'] == true).length;
    final ratio = req.isEmpty ? 1.0 : done / req.length;
    return Container(padding: const EdgeInsets.fromLTRB(T.inset, 10, T.s12, 10), decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0x14000000)))), child: Row(children: [
      CircleAvatar(radius: 18, backgroundColor: T.ink, child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_greet, style: T.caption), Text(name, style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis)])),
      if (ratio < 1) Tooltip(message: 'Start selling', child: InkWell(onTap: () => setState(() => tab = 0), customBorder: const CircleBorder(), child: SizedBox(width: 44, height: 44, child: Stack(alignment: Alignment.center, children: [
        SizedBox(width: 36, height: 36, child: CircularProgressIndicator(value: ratio, strokeWidth: 3, color: T.ink, backgroundColor: T.surfaceSoft)),
        Text('$done/${req.length}', style: T.caption.copyWith(fontWeight: FontWeight.w700)),
      ])))),
      IconButton(tooltip: 'New orders', onPressed: () => setState(() => tab = 1), icon: Badge(isLabelVisible: newOrders > 0, label: Text('$newOrders'), child: const Icon(Icons.notifications_none_rounded))),
    ]));
  }

  Widget _pill() {
    Widget item(int i, IconData off, IconData on, String label, {int badge = 0}) {
      final sel = tab == i;
      return Expanded(child: InkWell(borderRadius: BorderRadius.circular(28), onTap: () { setState(() => tab = i); if (i == 0 || i == 1) loadDash(); }, child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), decoration: BoxDecoration(color: sel ? T.surfaceSoft : Colors.transparent, borderRadius: BorderRadius.circular(20)),
          child: Badge(isLabelVisible: badge > 0, label: Text('$badge'), child: Icon(sel ? on : off, size: 24, color: sel ? T.ink : T.muted))),
        Text(label, style: T.caption.copyWith(fontWeight: sel ? FontWeight.w700 : FontWeight.w500, color: sel ? T.ink : T.muted)),
      ]))));
    }
    return SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 10), child: Material(elevation: 6, shadowColor: Colors.black26, borderRadius: BorderRadius.circular(32), color: Colors.white,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Row(children: [
        item(0, Icons.home_outlined, Icons.home_rounded, 'Home'),
        item(1, Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Orders', badge: newOrders),
        item(2, Icons.checkroom_outlined, Icons.checkroom_rounded, 'Products'),
        item(3, Icons.ios_share_outlined, Icons.ios_share_rounded, 'Share'),
        Expanded(child: InkWell(borderRadius: BorderRadius.circular(28), onTap: _moreSheet, child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Icon(Icons.layers_outlined, size: 24, color: T.muted)), Text('More', style: T.caption.copyWith(color: T.muted, fontWeight: FontWeight.w500))])))),
      ])))));
  }

  void _moreSheet() {
    Widget tile(IconData i, String t, String k) => InkWell(borderRadius: BorderRadius.circular(16), onTap: () { Navigator.pop(context); more(k); }, child: Padding(padding: const EdgeInsets.all(6), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 52, height: 52, decoration: BoxDecoration(color: T.surfaceSoft, borderRadius: BorderRadius.circular(16)), child: Icon(i, color: T.ink)), const SizedBox(height: 6),
      Text(t, style: T.caption.copyWith(color: T.ink), textAlign: TextAlign.center, maxLines: 2)])));
    showModalBottomSheet(context: context, showDragHandle: true, builder: (_) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s20), child: GridView.count(shrinkWrap: true, crossAxisCount: 3, childAspectRatio: 0.9, physics: const NeverScrollableScrollPhysics(), children: [
      tile(Icons.people_outline, 'Customers', 'customers'), tile(Icons.palette_outlined, 'Store design', 'design'), tile(Icons.settings_outlined, 'Settings', 'settings'),
      tile(Icons.workspace_premium_outlined, 'Plan and payment', 'account'),
    ]))));
  }

  @override
  Widget build(BuildContext context) {
    if (loadErr != null && ov == null) return Scaffold(body: SafeArea(child: ErrorState(loadErr!, onRetry: load)));
    if (ov == null) return const Scaffold(body: Center(child: CircularProgressIndicator(color: T.primary)));
    final o = ov!;
    if (dash == null) loadDash();
    final pages = [
      LiteHome(widget.api, base, o, go),
      LiteOrders(widget.api, base, onCount: (n) { if (n != newOrders) setState(() => newOrders = n); }),
      LiteProducts(widget.api, base, o, load),
      LiteShare(url, o),
    ];
    return Scaffold(
      body: SafeArea(bottom: false, child: Column(children: [_topBar(o), Expanded(child: IndexedStack(index: tab, children: pages))])),
      bottomNavigationBar: _pill(),
    );
  }
}

Widget _planBanner(Map o) {
  final p = o['plan'] as Map;
  final st = '${p['state']}';
  if (st == 'active' && (p['days_left'] as num) > 5) return const SizedBox.shrink();
  final expired = st == 'expired';
  final text = expired
      ? 'Your store is paused. Pay Rs 59 in Account to turn it back on.'
      : st == 'trial' ? 'Free trial: ${p['days_left']} day${p['days_left'] == 1 ? '' : 's'} left.' : 'Renews in ${p['days_left']} days.';
  return Container(width: double.infinity, margin: const EdgeInsets.only(bottom: T.s12), padding: const EdgeInsets.all(T.s12),
      decoration: BoxDecoration(color: expired ? T.errorSoft : T.warningSoft, borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(color: expired ? T.error : T.warning, fontWeight: FontWeight.w600)));
}

class LiteProducts extends StatefulWidget {
  const LiteProducts(this.api, this.base, this.ov, this.reloadOv, {super.key});
  final Api api;
  final String base;
  final Map ov;
  final Future<void> Function() reloadOv;
  @override
  State<LiteProducts> createState() => _LiteProductsState();
}

class _LiteProductsState extends State<LiteProducts> {
  List? items;
  String? err;
  int max = 50;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final j = await widget.api.call('GET', '${widget.base}/lite/products') as Map;
      if (mounted) setState(() { items = j['products'] as List; max = (j['max'] as num).toInt(); err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> open([Map? p]) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LiteProductForm(widget.api, widget.base, p)));
    if (ok == true) { await load(); widget.reloadOv(); }
  }

  @override
  Widget build(BuildContext context) {
    if (err != null && items == null) return ErrorState(err!, onRetry: load);
    if (items == null) return const ListSkeleton();
    final list = items!;
    return Scaffold(backgroundColor: Colors.transparent, floatingActionButton: FloatingActionButton(heroTag: null, tooltip: 'Add product', onPressed: () => open(), child: const Icon(Icons.add_rounded)), body: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(T.inset, T.s16, T.inset, 0), child: Column(children: [
        Row(children: [
          Expanded(child: Text('Products (${list.length}/$max)', style: T.section)),
        ]),
        const SizedBox(height: T.s12),
        _planBanner(widget.ov),
      ])),
      Expanded(child: list.isEmpty
          ? EmptyState(icon: Icons.checkroom_outlined, title: 'Add your first product', body: 'Add a photo, a name and a price. Then share your link.', cta: 'Add product', onCta: () => open())
          : RefreshIndicator(onRefresh: load, child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, 90), itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1, color: T.line),
              itemBuilder: (_, i) {
                final p = list[i] as Map;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: PhotoThumb(p['image_url'] as String?),
                  title: Text('${p['title']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${rupees(p['price_paise'] as num)}${p['sold_out'] == true ? '  ·  Sold out' : ''}  ·  ${p['taps_7d']} taps this week'),
                  trailing: IconButton(tooltip: 'Share product', icon: const Icon(Icons.ios_share_rounded), onPressed: () => Share.share('${p['title']}: ${widget.api.baseUrl}/s/${(widget.ov['store'] as Map)['slug']}/p/${p['id']}')),
                  onTap: () => open(p),
                );
              }))),
    ]));
  }
}

class LiteProductForm extends StatefulWidget {
  const LiteProductForm(this.api, this.base, this.p, {super.key});
  final Api api;
  final String base;
  final Map? p;
  @override
  State<LiteProductForm> createState() => _LiteFormState();
}

class _LiteFormState extends State<LiteProductForm> {
  final title = TextEditingController(), price = TextEditingController(), cmp = TextEditingController(), desc = TextEditingController(), opts = TextEditingController();
  bool soldOut = false, busy = false;
  String? err, catId;
  List cats = [];
  final List<Uint8List> newPhotos = [];
  List existing = [];
  String? get pid => widget.p?['id'] as String?;

  @override
  void initState() {
    super.initState();
    final p = widget.p;
    if (p != null) {
      title.text = '${p['title']}';
      price.text = _rs(p['price_paise']);
      if (p['compare_at_paise'] != null) cmp.text = _rs(p['compare_at_paise']);
      desc.text = '${p['description'] ?? ''}';
      opts.text = ((p['options'] as List?) ?? []).join(', ');
      soldOut = p['sold_out'] == true;
      catId = p['category_id'] as String?;
      loadImages();
    }
    loadCats();
  }

  Future<void> loadCats() async {
    try { final j = await widget.api.call('GET', '${widget.base}/lite/settings') as Map; if (mounted) setState(() { cats = j['categories'] as List; if (catId != null && !cats.any((c) => c['id'] == catId)) catId = null; }); } catch (_) {}
  }

  String _rs(dynamic paise) { final v = (paise as num).toInt(); return v % 100 == 0 ? '${v ~/ 100}' : (v / 100).toStringAsFixed(2); }

  Future<void> loadImages() async {
    try {
      final j = await widget.api.call('GET', '${widget.base}/products/$pid/images') as Map;
      if (mounted) setState(() => existing = j['images'] as List);
    } catch (_) {}
  }

  int get photoCount => existing.length + newPhotos.length;

  Future<void> addPhoto() async {
    if (photoCount >= 4) return toast(context, 'Up to 4 photos per product.');
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (f != null) { final b = await f.readAsBytes(); setState(() => newPhotos.add(b)); }
    } catch (e) { if (mounted) toast(context, friendly(e)); }
  }

  Future<void> removeExisting(Map im) async {
    try { await widget.api.call('DELETE', '${widget.base}/products/$pid/images/${im['id']}'); await loadImages(); }
    catch (e) { if (mounted) toast(context, friendly(e)); }
  }

  Future<void> save() async {
    final t = title.text.trim();
    final pr = parseRupees(price.text);
    final cp = cmp.text.trim().isEmpty ? null : parseRupees(cmp.text);
    if (t.isEmpty) return setState(() => err = 'Enter a product name.');
    if (pr == null || pr < 100) return setState(() => err = 'Enter a price, like 499.');
    if (cmp.text.trim().isNotEmpty && (cp == null || cp < pr)) return setState(() => err = 'The original price must be higher than the price.');
    final o = opts.text.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    setState(() { busy = true; err = null; });
    final body = {'title': t, 'price_paise': pr, 'compare_at_paise': cp, 'description': desc.text.trim(), 'options': o, 'sold_out': soldOut, 'category_id': catId};
    try {
      String id = pid ?? '';
      if (pid == null) { id = ((await widget.api.call('POST', '${widget.base}/lite/products', body)) as Map)['id'] as String; }
      else { await widget.api.call('PATCH', '${widget.base}/lite/products/$pid', body); }
      var failed = 0;
      for (final b in newPhotos) {
        try { await widget.api.upload('${widget.base}/products/$id/images', b, 'image/jpeg'); } catch (_) { failed++; }
      }
      if (!mounted) return;
      if (failed > 0) toast(context, '$failed photo${failed == 1 ? '' : 's'} did not upload. Open the product and add again.');
      Navigator.pop(context, true);
    } catch (e) { setState(() { busy = false; err = friendly(e); }); }
  }

  Future<void> remove() async {
    if (!await confirmSheet(context, title: 'Delete this product?', body: 'It will disappear from your store.', confirm: 'Delete', destructive: true)) return;
    try { await widget.api.call('DELETE', '${widget.base}/lite/products/$pid'); if (mounted) Navigator.pop(context, true); }
    catch (e) { if (mounted) toast(context, friendly(e)); }
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: pid == null ? 'Add product' : 'Edit product',
        actions: [if (pid != null) IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline_rounded), onPressed: busy ? null : remove)],
        action: FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Saving...' : 'Save')),
        children: [
          const SizedBox(height: T.s8),
          SizedBox(height: 92, child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final im in existing) _thumb(Image.network((im as Map)['thumb_url'] as String, fit: BoxFit.cover), () => removeExisting(im)),
            for (var i = 0; i < newPhotos.length; i++) _thumb(Image.memory(newPhotos[i], fit: BoxFit.cover), () => setState(() => newPhotos.removeAt(i))),
            if (photoCount < 4) InkWell(onTap: busy ? null : addPhoto, child: Container(width: 88, height: 88, decoration: BoxDecoration(color: T.surfaceSoft, borderRadius: BorderRadius.circular(12)),
                child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_a_photo_outlined, color: T.ink), SizedBox(height: 4), Text('Photo', style: T.bodySmall)]))),
          ])),
          const SizedBox(height: T.s16),
          TextField(controller: title, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Product name')),
          const SizedBox(height: T.s12),
          Row(children: [
            Expanded(child: TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price', prefixText: '₹ '))),
            const SizedBox(width: T.s12),
            Expanded(child: TextField(controller: cmp, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Original price', prefixText: '₹ ', helperText: 'Optional'))),
          ]),
          const SizedBox(height: T.s12),
          if (cats.isNotEmpty) ...[DropdownButtonFormField<String?>(initialValue: catId, decoration: const InputDecoration(labelText: 'Category'), items: [const DropdownMenuItem<String?>(value: null, child: Text('No category')), for (final c in cats) DropdownMenuItem<String?>(value: c['id'] as String, child: Text('${c['name']}'))], onChanged: (v) => setState(() => catId = v)), const SizedBox(height: T.s12)],
          TextField(controller: opts, decoration: const InputDecoration(labelText: 'Sizes or options', helperText: 'Optional, separate with commas: S, M, L')),
          const SizedBox(height: T.s12),
          TextField(controller: desc, maxLines: 4, maxLength: 1000, decoration: const InputDecoration(labelText: 'Description (optional)')),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Sold out'), subtitle: const Text('Customers cannot order while this is on'), value: soldOut, onChanged: (v) => setState(() => soldOut = v)),
          if (err != null) Padding(padding: const EdgeInsets.only(top: T.s8), child: Text(err!, style: const TextStyle(color: T.error))),
        ],
      );

  Widget _thumb(Widget img, VoidCallback onRemove) => Padding(padding: const EdgeInsets.only(right: 8), child: Stack(children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 88, height: 88, child: img)),
        Positioned(right: 2, top: 2, child: InkWell(onTap: onRemove, child: Container(decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle), padding: const EdgeInsets.all(3), child: const Icon(Icons.close, size: 16, color: Colors.white)))),
      ]));
}

class LiteShare extends StatelessWidget {
  const LiteShare(this.url, this.ov, {super.key});
  final String url;
  final Map ov;
  @override
  Widget build(BuildContext context) {
    final name = '${(ov['store'] as Map)['name']}';
    return ListView(padding: const EdgeInsets.all(T.inset), children: [
      const Text('Share your store', style: T.section), const SizedBox(height: T.s12),
      _planBanner(ov),
      AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(url, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: T.s12),
        Text('${ov['taps_7d']} "Order on WhatsApp" taps in the last 7 days', style: T.bodySmall),
      ])),
      const SizedBox(height: T.s12),
      FilledButton.icon(onPressed: () => Share.share('Shop at $name: $url'), icon: const Icon(Icons.ios_share_rounded), label: const Text('Share on WhatsApp and more')),
      const SizedBox(height: T.s8),
      OutlinedButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: url)); toast(context, 'Link copied'); }, icon: const Icon(Icons.copy_rounded), label: const Text('Copy link')),
      const SizedBox(height: T.s8),
      OutlinedButton.icon(onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication), icon: const Icon(Icons.open_in_new_rounded), label: const Text('View my store')),
      const SizedBox(height: T.s24),
      Center(child: QrImageView(data: url, size: 200)),
      const SizedBox(height: T.s8),
      const Center(child: Text('Customers can scan this to open your store.', style: T.bodySmall)),
    ]);
  }
}

class LiteAccount extends StatefulWidget {
  const LiteAccount(this.api, this.base, this.ov, this.reload, this.logout, {super.key});
  final Api api;
  final String base;
  final Map ov;
  final Future<void> Function() reload, logout;
  @override
  State<LiteAccount> createState() => _LiteAccountState();
}

class _LiteAccountState extends State<LiteAccount> {
  final ref = TextEditingController();
  bool busy = false;
  String? err;

  Future<void> sendRef() async {
    final r = ref.text.trim();
    if (!RegExp(r'^[A-Za-z0-9]{8,30}$').hasMatch(r)) return setState(() => err = 'Enter the UPI reference number from your payment (8 to 30 letters or digits).');
    setState(() { busy = true; err = null; });
    try {
      await widget.api.call('POST', '${widget.base}/billing/lite-payments', {'upi_ref': r});
      ref.clear();
      if (mounted) toast(context, 'Sent. We will confirm your payment soon.');
      await widget.reload();
    } catch (e) { err = friendly(e); }
    if (mounted) setState(() => busy = false);
  }

  Future<void> payUpi(Map pay) async {
    final uri = Uri(scheme: 'upi', host: 'pay', queryParameters: {'pa': '${pay['upi_id']}', 'pn': '${pay['payee']}'.isEmpty ? 'Store plan' : '${pay['payee']}', 'am': '59.00', 'cu': 'INR', 'tn': 'Lite plan'});
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) toast(context, 'No UPI app found. Copy the UPI ID and pay from any UPI app.');
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.ov, p = o['plan'] as Map, pay = o['pay'] as Map, st = o['store'] as Map;
    final payments = (o['payments'] as List).cast<Map>();
    final hasPending = payments.any((x) => x['status'] == 'pending');
    final state = '${p['state']}';
    return ListView(padding: const EdgeInsets.all(T.inset), children: [
      const Text('Account', style: T.section), const SizedBox(height: T.s12),
      AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${st['name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(height: 4),
        Text('WhatsApp +91 ${st['whatsapp_number']}', style: T.bodySmall),
      ])),
      const SizedBox(height: T.s12),
      AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Light plan', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
          Pill(state == 'expired' ? 'Paused' : state == 'trial' ? 'Free trial' : 'Active', tone: state == 'expired' ? Tone.error : state == 'trial' ? Tone.warning : Tone.success),
        ]),
        const SizedBox(height: 4),
        Text('Rs 59 per month. ${state == 'expired' ? 'Your store is paused until you pay.' : '${p['days_left']} days left.'}', style: T.bodySmall),
      ])),
      const SizedBox(height: T.s16),
      const Text('Pay Rs 59 by UPI', style: T.section), const SizedBox(height: T.s8),
      if ('${pay['upi_id']}'.isEmpty)
        const Text('Payment details are not ready yet. Please check again soon.', style: T.bodySmall)
      else ...[
        Text('1. Pay Rs 59 to ${pay['upi_id']}${'${pay['payee']}'.isEmpty ? '' : ' (${pay['payee']})'}.', style: T.bodySmall),
        const SizedBox(height: T.s8),
        Row(children: [
          Expanded(child: FilledButton(onPressed: () => payUpi(pay), child: const Text('Open UPI app'))),
          const SizedBox(width: T.s8),
          OutlinedButton(onPressed: () { Clipboard.setData(ClipboardData(text: '${pay['upi_id']}')); toast(context, 'UPI ID copied'); }, child: const Text('Copy ID')),
        ]),
        const SizedBox(height: T.s12),
        const Text('2. Type the UPI reference number from the payment, so we can confirm it.', style: T.bodySmall),
        const SizedBox(height: T.s8),
        TextField(controller: ref, enabled: !hasPending && !busy, decoration: const InputDecoration(labelText: 'UPI reference number')),
        if (err != null) Padding(padding: const EdgeInsets.only(top: T.s8), child: Text(err!, style: const TextStyle(color: T.error))),
        const SizedBox(height: T.s8),
        FilledButton(onPressed: hasPending || busy ? null : sendRef, child: Text(hasPending ? 'Waiting for confirmation' : busy ? 'Sending...' : 'I have paid')),
      ],
      if (payments.isNotEmpty) ...[
        const SizedBox(height: T.s20), const Text('Payments', style: T.section), const SizedBox(height: T.s8),
        for (final x in payments) ListTile(contentPadding: EdgeInsets.zero, title: Text('${x['upi_ref']}'), subtitle: Text(shortDate('${x['created_at']}')),
            trailing: Pill('${x['status']}' == 'approved' ? 'Confirmed' : '${x['status']}' == 'rejected' ? 'Not found' : 'Checking', tone: '${x['status']}' == 'approved' ? Tone.success : '${x['status']}' == 'rejected' ? Tone.error : Tone.warning)),
      ],
      const SizedBox(height: T.s24),
      OutlinedButton(onPressed: widget.logout, child: const Text('Log out')),
    ]);
  }
}

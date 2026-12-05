import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dash.dart';
import 'home.dart';
import 'products.dart';
import 'i18n.dart';
import 'theme.dart';

const swatches = ['#B3214F', '#1B6B4F', '#1F4E9C', '#7A3FA0', '#C2570C', '#17181A', '#0E7C86', '#9C6B1F'];

/// Tab 1: the shop link, share buttons, QR and the way into editing the storefront.
class StoreTab extends StatefulWidget {
  const StoreTab(this.shop, {super.key, this.pickRange});
  final Shop shop;
  /// Test hook for the calendar sheet.
  final Future<DateTimeRange?> Function(BuildContext)? pickRange;
  @override
  State<StoreTab> createState() => _StoreTabState();
}

class _StoreTabState extends State<StoreTab> {
  Map? ov, dash, counts;
  List prods = [];
  String? err;

  @override
  void initState() { super.initState(); load(); widget.shop.orderPing.addListener(load); }
  @override
  void dispose() { widget.shop.orderPing.removeListener(load); super.dispose(); }

  Future<void> load() async {
    try {
      final j = await widget.shop.api.call('GET', '${widget.shop.base}/lite') as Map;
      if (mounted) setState(() { ov = j; err = null; });
      try {
        final d = await widget.shop.api.call('GET', '${widget.shop.base}/lite/dashboard') as Map;
        if (mounted) setState(() => dash = d);
      } catch (_) {}
      try {
        final o = await widget.shop.api.call('GET', '${widget.shop.base}/lite/orders') as Map;
        if (mounted) setState(() => counts = (o['counts'] as Map?) ?? {});
      } catch (_) {}
      try {
        final pr = await widget.shop.api.call('GET', '${widget.shop.base}/lite/products') as Map;
        if (mounted) setState(() => prods = (pr['products'] as List?) ?? []);
      } catch (_) {}
    } catch (e) {
      if (mounted) setState(() => err = errText(e));
    }
  }

  Future<void> shareWa() async {
    final nm = widget.shop.name.isEmpty ? 'Our shop' : widget.shop.name;
    final msg = '$nm is now online.\n\nSee our collection and order here:\n${widget.shop.url}';
    await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
  }

  Future<void> edit() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditLook(widget.shop)));
    load();
  }

  @override
  Widget build(BuildContext context) {
    final plan = ov?['plan'] as Map?;
    final store = ov?['store'] as Map?;
    final recent = (dash?['recent'] as List?) ?? [];
    final newCount = recent.where((o) => (o as Map)['status'] == 'new').length;
    int cnt(String k) => ((counts?[k]) as num?)?.toInt() ?? 0;
    final nShip = cnt('preparing') + cnt('ready');
    final todo = {for (final c in ((dash?['checklist'] as List?) ?? [])) (c as Map)['key']: c['done'] == true};
    List<(IconData, String, String, VoidCallback)> stockRows() {
      final low = [for (final p in prods) if ((p as Map)['sold_out'] == true || (p['stock'] != null && (p['stock'] as num) <= 5)) p];
      low.sort((a, b) => ((a['sold_out'] == true) ? 0 : 1).compareTo((b['sold_out'] == true) ? 0 : 1));
      Future<void> open(Map p) async { await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ProductEdit(widget.shop, p))); load(); }
      return [
        for (final p in low.take(2).cast<Map>())
          p['sold_out'] == true
              ? (Icons.remove_shopping_cart_outlined, '${p['title']} is sold out', 'Add stock or keep it hidden', () => open(p))
              : (Icons.inventory_2_outlined, '${p['title']}: only ${p['stock']} left', 'Add more stock', () => open(p)),
        if (low.length > 2) (Icons.inventory_2_outlined, '${low.length - 2} more products low on stock', 'Open Products', () => widget.shop.goTab.value = 1),
      ];
    }
    final actions = <(IconData, String, String, VoidCallback)>[
      if (nShip > 0) (Icons.local_shipping_outlined, 'Ship $nShip confirmed ${nShip == 1 ? 'order' : 'orders'}', 'Pack and mark as shipped', () => widget.shop.goTab.value = 2),
      ...stockRows(),
      if (todo['products'] == false) (Icons.add_photo_alternate_outlined, 'Add your first product', 'Your shop is empty', () => widget.shop.goTab.value = 1),
      if (todo['brand'] == false) (Icons.palette_outlined, 'Add your logo and cover', 'Make the shop look yours', edit),
      if (todo['share'] == false) (Icons.send_outlined, 'Share your shop link', 'Your first order starts here', shareWa),
    ];
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
        child: Row(children: [
          Expanded(child: Text(t('mystore'), style: Theme.of(context).textTheme.headlineMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
          IconButton(
            key: const Key('bell'),
            onPressed: () => showAlerts(context, (dash?['recent'] as List?) ?? [], (id) { widget.shop.focusOrder.value = id; widget.shop.goTab.value = 2; }),
            icon: Badge(isLabelVisible: newCount > 0, label: Text('$newCount'), child: const Icon(Icons.notifications_none_rounded, size: 28)),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (err != null) Card1(child: Text(err!)),
          if (store != null)
            Card1(
              child: Row(children: [
                Container(
                  width: 54, height: 54,
                  decoration: BoxDecoration(color: lime, borderRadius: BorderRadius.circular(16)),
                  clipBehavior: Clip.antiAlias,
                  alignment: Alignment.center,
                  child: store['logo_url'] != null
                      ? Image.network('${store['logo_url']}', fit: BoxFit.cover, width: 54, height: 54, errorBuilder: (_, _, _) => const Icon(Icons.storefront))
                      : Text('${store['name']}'.characters.first.toUpperCase(), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 14),
                Expanded(child: Text('${store['name']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis)),
              ]),
            ),
          if (plan != null && plan['state'] == 'expired')
            Card1(
              child: Row(children: [
                Icon(plan['state'] == 'expired' ? Icons.lock_clock_outlined : Icons.timer_outlined, color: plan['state'] == 'expired' ? const Color(0xFFB3261E) : mut),
                const SizedBox(width: 12),
                Expanded(child: Text(plan['state'] == 'expired' ? t('expired') : '${plan['days_left']} ${t('daysleft')}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
              ]),
            ),
          if (dash != null) ...[
            SalesCard((from, to) async => await widget.shop.api.call('GET', '${widget.shop.base}/lite/sales?from=$from&to=$to') as Map, pickRange: widget.pickRange),
          ],
          if (dash != null && counts != null) ActionList(actions),
          QuickActions([
            (Icons.storefront_outlined, 'See my store', () => launchUrl(Uri.parse(widget.shop.url), mode: LaunchMode.externalApplication)),
            (Icons.share_outlined, 'Share', shareWa),
            (Icons.palette_outlined, 'Edit look', edit),
          ]),
          if (dash != null) TopSellers((dash!['top_products'] as List?) ?? [], prods),
          Row(children: [
            Expanded(child: Big(t('copy'), () async { await Clipboard.setData(ClipboardData(text: widget.shop.url)); if (context.mounted) toast(context, t('copied')); }, color: Colors.white, border: true, icon: Icons.copy_outlined)),
          ]),
          const SizedBox(height: 6),
          Center(child: TextButton.icon(
            onPressed: () => showModalBottomSheet(context: context, backgroundColor: bg, builder: (_) => Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: line)), child: QrImageView(data: widget.shop.url, size: 200, padding: EdgeInsets.zero)),
              const SizedBox(height: 12),
              Text(t('scan'), textAlign: TextAlign.center, style: const TextStyle(color: mut, fontSize: 14)),
            ]))),
            icon: const Icon(Icons.qr_code_2, color: mut),
            label: Text(t('showqr'), style: const TextStyle(color: mut, fontSize: 15)),
          )),
        ]),
      ),
    ]);
  }
}

/// Logo, cover, colour, tagline and about text. One screen, one Save button.
class EditLook extends StatefulWidget {
  const EditLook(this.shop, {super.key});
  final Shop shop;
  @override
  State<EditLook> createState() => _EditLookState();
}

class _EditLookState extends State<EditLook> {
  final tag = TextEditingController(), about = TextEditingController(), insta = TextEditingController(), addr = TextEditingController(), ret = TextEditingController();
  Map? s;
  String color = '#B3214F';
  bool busy = false;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final j = await widget.shop.api.call('GET', '${widget.shop.base}/lite/settings') as Map;
      if (!mounted) return;
      setState(() {
        s = j;
        color = '${j['brand_color'] ?? '#1B6B4F'}'.toUpperCase();
        if (tag.text.isEmpty) tag.text = '${j['tagline'] ?? ''}';
        if (about.text.isEmpty) about.text = '${j['about'] ?? ''}';
        if (insta.text.isEmpty) insta.text = '${j['instagram'] ?? ''}';
        if (addr.text.isEmpty) addr.text = '${j['address'] ?? ''}';
        
      });
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> pick(String kind) async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: kind == 'hero' ? 1600 : 600, imageQuality: 85);
      if (f == null) return;
      setState(() => busy = true);
      await widget.shop.api.upload('${widget.shop.base}/brand-image?kind=$kind', await f.readAsBytes());
      await load();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/settings', {'brand_color': color, 'tagline': tag.text.trim(), 'about': about.text.trim(), 'instagram': insta.text.trim(), 'address': addr.text.trim()});
      if (!mounted) return;
      toast(context, t('saved'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) { toast(context, errText(e)); setState(() => busy = false); }
    }
  }

  Widget label(String x) => Padding(padding: const EdgeInsets.only(left: 4, bottom: 8, top: 18), child: Text(x, style: const TextStyle(color: mut, fontSize: 14)));

  @override
  Widget build(BuildContext context) {
    final logo = s?['logo_url'] as String?, hero = s?['hero_url'] as String?;
    Widget pickBox(String text, String? url, String kind, {double h = 96, double? w}) => GestureDetector(
          onTap: busy ? null : () => pick(kind),
          child: Container(
            width: w, height: h,
            decoration: BoxDecoration(color: const Color(0xFFEFEDE6), borderRadius: BorderRadius.circular(20)),
            clipBehavior: Clip.antiAlias,
            child: url != null
                ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined))
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.add_a_photo_outlined, color: mut), const SizedBox(height: 6), Text(text, style: const TextStyle(color: mut, fontWeight: FontWeight.w600))]),
          ),
        );
    return Scaffold(
      appBar: AppBar(backgroundColor: bg, surfaceTintColor: bg, title: Text(t('editshop'), style: const TextStyle(fontWeight: FontWeight.w600))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 40), children: [
        label(t('logo')),
        Align(alignment: Alignment.centerLeft, child: pickBox(t('logo'), logo, 'logo', w: 96)),
        label(t('cover')),
        pickBox(t('cover'), hero, 'hero', h: 150),
        label(t('colour')),
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final h in swatches)
            GestureDetector(
              onTap: () => setState(() => color = h),
              child: Container(width: 48, height: 48, decoration: BoxDecoration(color: hexColor(h), shape: BoxShape.circle, border: Border.all(color: color == h ? ink : Colors.transparent, width: 3)), child: color == h ? const Icon(Icons.check, color: Colors.white) : null),
            ),
        ]),
        label(t('tagline')),
        TextField(controller: tag, maxLength: 120, style: const TextStyle(fontSize: 17), buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null),
        label(t('about')),
        TextField(controller: about, maxLines: 4, maxLength: 400, style: const TextStyle(fontSize: 17), buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null),
        label(t('address')),
        TextField(key: const Key('f_addr'), controller: addr, maxLines: 2, maxLength: 200, style: const TextStyle(fontSize: 17), buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null),
        label(t('insta')),
        TextField(key: const Key('f_insta'), controller: insta, maxLength: 120, keyboardType: TextInputType.url, style: const TextStyle(fontSize: 17), decoration: const InputDecoration(hintText: '@yourshop'), buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null),
        const SizedBox(height: 24),
        Big(t('save'), save, busy: busy),
      ]),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dash.dart';
import 'home.dart';
import 'products.dart';
import 'qr.dart';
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
  List allOrders = [];
  List prods = [];
  String? err;

  late final Listenable refresher = Listenable.merge([widget.shop.tick, widget.shop.orderPing]);
  void _again() => load(quiet: true);
  @override
  void initState() { super.initState(); load(); refresher.addListener(_again); }
  @override
  void dispose() { refresher.removeListener(_again); super.dispose(); }

  Future<void> load({bool quiet = false}) async {
    try {
      final j = await widget.shop.api.call('GET', '${widget.shop.base}/lite') as Map;
      if (mounted) setState(() { ov = j; err = null; });
      try {
        final d = await widget.shop.api.call('GET', '${widget.shop.base}/lite/dashboard') as Map;
        if (mounted) setState(() => dash = d);
      } catch (_) {}
      try {
        final o = await widget.shop.api.call('GET', '${widget.shop.base}/lite/orders') as Map;
        if (mounted) setState(() { counts = (o['counts'] as Map?) ?? {}; allOrders = (o['orders'] as List?) ?? []; });
      } catch (_) {}
      try {
        final pr = await widget.shop.api.call('GET', '${widget.shop.base}/lite/products') as Map;
        if (mounted) setState(() => prods = (pr['products'] as List?) ?? []);
      } catch (_) {}
    } catch (e) {
      if (mounted && !quiet) setState(() => err = errText(e));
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
    // bell: orders waiting for the owner, plus orders the buyer has just confirmed (not shipped yet)
    final bell = [
      for (final o in allOrders) if ((o as Map)['status'] == 'new') o,
      for (final o in allOrders) if ((o as Map)['status'] == 'preparing' && o['confirmed_by'] == 'customer') o,
    ];
    final newCount = bell.length;
    int cnt(String k) => ((counts?[k]) as num?)?.toInt() ?? 0;
    final nShip = cnt('preparing') + cnt('ready');
    final todo = {for (final c in ((dash?['checklist'] as List?) ?? [])) (c as Map)['key']: c['done'] == true};
    List<(IconData, String, String, VoidCallback)> stockRows() {
      final low = [for (final p in prods) if ((p as Map)['sold_out'] == true) p];
      Future<void> open(Map p) async { await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ProductEdit(widget.shop, p))); load(); }
      return [
        for (final p in low.take(2).cast<Map>())
          (Icons.remove_shopping_cart_outlined, '${p['title']} is sold out', 'Add stock or keep it hidden', () => open(p)),
        if (low.length > 2) (Icons.remove_shopping_cart_outlined, '${low.length - 2} more products sold out', 'Open Products', () => widget.shop.goTab.value = 1),
      ];
    }
    final actions = <(IconData, String, String, VoidCallback)>[
      if (nShip > 0) (Icons.local_shipping_outlined, 'Ship $nShip confirmed ${nShip == 1 ? 'order' : 'orders'}', 'Pack and mark as shipped', () => widget.shop.goTab.value = 2),
      ...stockRows(),
      if (todo['products'] == false) (Icons.add_photo_alternate_outlined, 'Add your first product', 'Your shop is empty', () => widget.shop.goTab.value = 1),
      if (todo['brand'] == false) (Icons.palette_outlined, 'Add your logo and cover', 'Make the shop look yours', edit),
      if (todo['share'] == false) (Icons.send_outlined, 'Share your shop link', 'Your first order starts here', shareWa),
    ];
    return RefreshIndicator(color: ink, onRefresh: () async { widget.shop.tick.value++; await load(); }, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
        child: Row(children: [
          Expanded(child: Text(t('mystore'), style: Theme.of(context).textTheme.headlineMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
          IconButton(
            key: const Key('bell'),
            onPressed: () => showAlerts(context, bell, (id) { widget.shop.focusOrder.value = id; widget.shop.goTab.value = 2; }),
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
            SalesCard((from, to) async => await widget.shop.api.call('GET', '${widget.shop.base}/lite/sales?from=$from&to=$to') as Map, pickRange: widget.pickRange, refresh: refresher),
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
            onPressed: () => showQrSheet(context, name: '${store?['name'] ?? widget.shop.name}', url: widget.shop.url, logo: store?['logo_url'] as String?),
            icon: const Icon(Icons.qr_code_2, color: mut),
            label: Text(t('showqr'), style: const TextStyle(color: mut, fontSize: 15)),
          )),
        ]),
      ),
    ]));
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

  List<String> get slides => ((s?['slides'] as List?) ?? const []).map((e) => '$e').toList();

  Future<void> addSlide() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
      if (f == null) return;
      setState(() => busy = true);
      await widget.shop.api.upload('${widget.shop.base}/slides', await f.readAsBytes());
      await load();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> removeSlide(int i) async {
    try {
      setState(() => busy = true);
      await widget.shop.api.call('DELETE', '${widget.shop.base}/slides?i=$i');
      await load();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> setSlideshow(bool v) async {
    try {
      setState(() => busy = true);
      await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/settings', {'slideshow': v});
      await load();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Widget slideshowCard() {
    final list = slides, on = s?['slideshow'] == true, n = list.length;
    Widget slot(int i) {
      if (i < n) {
        return AspectRatio(aspectRatio: 1, child: Container(
          key: Key('slide_$i'),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xFFEFEDE6)),
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            list[i].startsWith('data:') ? Image.memory(UriData.parse(list[i]).contentAsBytes(), fit: BoxFit.cover) : Image.network(list[i], fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined, color: mut)),
            Positioned(top: 5, right: 5, child: GestureDetector(
              key: Key('slide_x_$i'),
              onTap: busy ? null : () => removeSlide(i),
              child: Container(width: 26, height: 26, decoration: BoxDecoration(color: ink.withValues(alpha: 0.62), shape: BoxShape.circle), child: const Icon(Icons.close, size: 15, color: Colors.white)),
            )),
          ]),
        ));
      }
      if (i == n) {
        return AspectRatio(aspectRatio: 1, child: GestureDetector(
          key: const Key('slide_add'),
          onTap: busy ? null : addSlide,
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: lime.withValues(alpha: 0.35), border: Border.all(color: lime, width: 1.5)),
            child: const Icon(Icons.add, color: ink, size: 26),
          ),
        ));
      }
      return AspectRatio(aspectRatio: 1, child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xFFF1F2EC))));
    }
    return Card1(pad: 16, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 38, height: 38, decoration: const BoxDecoration(color: Color(0xFFF1F2EC), shape: BoxShape.circle), child: const Icon(Icons.view_carousel_outlined, size: 20, color: ink)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('slideshow'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink)),
          const SizedBox(height: 2),
          Text(n < 2 ? t('ss_need') : (on ? t('ss_on') : t('ss_off')), style: const TextStyle(fontSize: 13, color: mut)),
        ])),
        Switch(key: const Key('slideshow_switch'), value: on && n >= 2, onChanged: (busy || n < 2) ? null : setSlideshow, activeThumbColor: Colors.white, activeTrackColor: ink, inactiveThumbColor: Colors.white, inactiveTrackColor: const Color(0xFFD5D7DB), trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent)),
      ]),
      const SizedBox(height: 16),
      Row(children: [for (var i = 0; i < 4; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: slot(i))]]),
      const SizedBox(height: 12),
      Text('$n of 4 photos', style: const TextStyle(fontSize: 13, color: mut, fontWeight: FontWeight.w600)),
    ]));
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
    final ssOn = s?['slideshow'] == true && slides.length >= 2;
    Widget pickBox(String text, String? url, String kind, {double h = 96, double? w}) => GestureDetector(
          onTap: busy ? null : () => pick(kind),
          child: Container(
            width: w, height: h,
            decoration: BoxDecoration(color: const Color(0xFFEFEDE6), borderRadius: BorderRadius.circular(22)),
            clipBehavior: Clip.antiAlias,
            child: url != null
                ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined))
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.add_a_photo_outlined, color: mut), const SizedBox(height: 6), Text(text, style: const TextStyle(color: mut, fontWeight: FontWeight.w600))]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(t('editshop'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 40), children: [
        label(t('logo')),
        Align(alignment: Alignment.centerLeft, child: pickBox(t('logo'), logo, 'logo', w: 96)),
        if (!ssOn) ...[
          label(t('cover')),
          pickBox(t('cover'), hero, 'hero', h: 150),
        ],
        SizedBox(height: ssOn ? 18 : 16),
        slideshowCard(),
        if (ssOn) Padding(padding: const EdgeInsets.only(left: 6, bottom: 4), child: Text(t('ss_cover_off'), key: const Key('cover_off_note'), style: const TextStyle(fontSize: 13, color: mut))),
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

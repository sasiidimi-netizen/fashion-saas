import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'api.dart';
import 'auth.dart';
import 'home.dart';
import 'i18n.dart';
import 'theme.dart';

const _sizeChoices = ['S', 'M', 'L', 'XL', 'XXL', 'Free'];

class ProductsTab extends StatefulWidget {
  const ProductsTab(this.shop, {super.key});
  final Shop shop;
  @override
  State<ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<ProductsTab> {
  List items = [];
  bool loading = true;
  String? err;

  @override
  void initState() { super.initState(); load(); widget.shop.tick.addListener(_tick); widget.shop.orderPing.addListener(load); }
  void _tick() { if (widget.shop.tab == 1) load(); }
  @override
  void dispose() { widget.shop.tick.removeListener(_tick); widget.shop.orderPing.removeListener(load); super.dispose(); }

  Future<void> load() async {
    try {
      final j = await widget.shop.api.call('GET', '${widget.shop.base}/lite/products') as Map;
      if (mounted) setState(() { items = j['products'] as List; loading = false; err = null; });
    } catch (e) {
      if (mounted) setState(() { loading = false; err = errText(e); });
    }
  }

  Future<void> open([Map? p]) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ProductEdit(widget.shop, p)));
    if (changed == true) load();
  }

  Widget tile(Map p) {
    final img = p['thumb_url'] as String?;
    return Card1(
      pad: 0,
      onTap: () => open(p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 1.15,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: Stack(fit: StackFit.expand, children: [
              Container(color: const Color(0xFFEFEDE6), child: img == null ? const Icon(Icons.image_outlined, color: mut, size: 34) : Image.network(img, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined, color: mut))),
              if (p['sold_out'] == true) Positioned(left: 8, top: 8, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(12)), child: Text(t('soldout'), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)))),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${p['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Row(children: [
              Text(rupees(p['price_paise'] as num), style: TextStyle(color: p['compare_at_paise'] != null ? ink : mut, fontSize: 15, fontWeight: p['compare_at_paise'] != null ? FontWeight.w700 : FontWeight.w400)),
              if (p['compare_at_paise'] != null && (p['compare_at_paise'] as num) > (p['price_paise'] as num)) ...[const SizedBox(width: 6), Text(rupees(p['compare_at_paise'] as num), style: const TextStyle(color: mut, fontSize: 13, decoration: TextDecoration.lineThrough))],
            ]),
            if (p['stock'] != null && p['sold_out'] != true) ...[
              const SizedBox(height: 6),
              if ((p['stock'] as num) <= 5)
                Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFFFF1D6), borderRadius: BorderRadius.circular(10)), child: Text(t('onlyleft').replaceFirst('{n}', '${p['stock']}'), style: const TextStyle(color: Color(0xFF8A5A00), fontSize: 12, fontWeight: FontWeight.w700)))
              else
                Text(t('instock').replaceFirst('{n}', '${p['stock']}'), style: const TextStyle(color: mut, fontSize: 13)),
            ],
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        Column(children: [
          ValueListenableBuilder<String>(valueListenable: lang, builder: (_, v, _) => TabHead(t('products'), lang: v, onLang: (c) => setLang(widget.shop.api, c))),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator(color: ink))
                : err != null
                    ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(err!), const SizedBox(height: 12), Big(t('retry'), load)])))
                    : items.isEmpty
                        ? Empty(Icons.checkroom_outlined, t('noproducts_t'), t('noproducts'))
                        : RefreshIndicator(
                            color: ink,
                            onRefresh: load,
                            child: GridView.count(
                              crossAxisCount: 2, mainAxisSpacing: 0, crossAxisSpacing: 12, childAspectRatio: 0.62,
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                              children: [for (final p in items) tile(p as Map)],
                            ),
                          ),
          ),
        ]),
        Positioned(right: 20, bottom: 16, left: 20, child: Big('+  ${t('addproduct')}', () => open())),
      ]);
}

class ProductEdit extends StatefulWidget {
  const ProductEdit(this.shop, this.product, {this.copy = false, super.key});
  final Shop shop;
  final Map? product;
  final bool copy;
  @override
  State<ProductEdit> createState() => _ProductEditState();
}

class _ProductEditState extends State<ProductEdit> {
  final title = TextEditingController(), price = TextEditingController(), newColour = TextEditingController(), newCat = TextEditingController(), stock = TextEditingController(), offer = TextEditingController();
  Set<String> sizes = {}, colours = {};
  bool soldOut = false, busy = false;
  List existing = [], cats = [];
  final List<Uint8List> fresh = [];
  String? catId, badF; // badF: which field failed validation (red outline on that field, no helper text)
  bool _dirty = false; // anything changed since the form opened or was last saved
  void mark() { if (!_dirty) setState(() => _dirty = true); }

  String? get pid => widget.copy ? null : widget.product?['id'] as String?;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p != null) {
      title.text = '${p['title']}';
      final pr = p['price_paise'] as num;
      String rs(num v) => v % 100 == 0 ? '${v ~/ 100}' : (v / 100).toStringAsFixed(2);
      final cmp = p['compare_at_paise'] as num?;
      if (cmp != null && cmp > pr) { price.text = rs(cmp); offer.text = rs(pr); } else { price.text = rs(pr); }
      sizes = {...((p['options'] as List?) ?? []).cast<String>()};
      colours = widget.copy ? {} : {...((p['colors'] as List?) ?? []).cast<String>()};
      soldOut = widget.copy ? false : p['sold_out'] == true;
      if (p['stock'] != null) stock.text = '${p['stock']}';
      catId = p['category_id'] as String?;
      if (!widget.copy) loadImages();
    }
    for (final c in [title, price, offer, stock, newCat]) c.addListener(mark); // after the initial values are set
    loadCats();
  }

  Future<void> loadImages() async {
    try {
      final j = await widget.shop.api.call('GET', '${widget.shop.base}/products/$pid/images') as Map;
      if (mounted) setState(() => existing = j['images'] as List);
    } catch (_) {}
  }

  Future<void> loadCats() async {
    try {
      final j = await widget.shop.api.call('GET', '${widget.shop.base}/lite/settings') as Map;
      if (mounted) setState(() { cats = j['categories'] as List; if (catId != null && !cats.any((c) => c['id'] == catId)) catId = null; });
    } catch (_) {}
  }

  Future<void> addPhoto() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, imageQuality: 75);
      if (f == null) return;
      final b = await f.readAsBytes();
      if (mounted) setState(() { fresh.add(b); mark(); });
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> removeExisting(Map im) async {
    try {
      await widget.shop.api.call('DELETE', '${widget.shop.base}/products/$pid/images/${im['id']}');
      mark();
      await loadImages();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> deleteCat() async {
    final id = catId;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('delcatq')),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('no'))), TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('yes')))],
      ),
    );
    if (ok != true) return;
    try {
      await widget.shop.api.call('DELETE', '${widget.shop.base}/lite/categories/$id');
      if (!mounted) return;
      setState(() { cats = cats.where((c) => (c as Map)['id'] != id).toList(); catId = null; mark(); });
      toast(context, t('catdeleted'));
    } catch (e) {
      if (mounted) { toast(context, errText(e)); await loadCats(); }
    }
  }

  Future<void> makeCat() async {
    final n = newCat.text.trim();
    if (n.isEmpty) return;
    try {
      final r = await widget.shop.api.call('POST', '${widget.shop.base}/lite/categories', {'name': n}) as Map;
      newCat.clear();
      await loadCats();
      if (mounted) setState(() { catId = r['id'] as String?; mark(); });
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> save() async {
    final paise = parseRupees(price.text);
    if (title.text.trim().isEmpty) { setState(() => badF = 'title'); return; }
    if (paise == null) { setState(() => badF = 'price'); return; }
    final offerPaise = offer.text.trim().isEmpty ? null : parseRupees(offer.text);
    if (offer.text.trim().isNotEmpty && (offerPaise == null || offerPaise >= paise)) { setState(() => badF = 'offer'); return; }
    final st = stock.text.trim();
    if (st.isNotEmpty && (int.tryParse(st) == null || int.parse(st) < 0 || int.parse(st) > 100000)) { setState(() => badF = 'stock'); return; }
    setState(() { busy = true; badF = null; });
    final order = [..._sizeChoices, ...sizes.where((s) => !_sizeChoices.contains(s))];
    final body = {
      'title': title.text.trim(),
      'price_paise': offerPaise ?? paise,
      'compare_at_paise': offerPaise == null ? null : paise,
      'options': [for (final s in order) if (sizes.contains(s)) s],
      'colors': colours.toList(),
      'sold_out': soldOut,
      'stock': stock.text.trim().isEmpty ? null : int.tryParse(stock.text.trim()),
      'category_id': catId,
    };
    try {
      var id = pid;
      if (id == null) {
        id = (await widget.shop.api.call('POST', '${widget.shop.base}/lite/products', body) as Map)['id'] as String;
      } else {
        await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/products/$id', body);
      }
      var failed = 0;
      for (final b in fresh) {
        try { await widget.shop.api.upload('${widget.shop.base}/products/$id/images', b); } catch (_) { failed++; }
      }
      if (!mounted) return;
      if (failed > 0) toast(context, errText(Exception('x'), 'photo'));
      setState(() => _dirty = false); // saved: the guard must let this pop through
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) { toast(context, errText(e)); setState(() => busy = false); }
    }
  }

  Future<void> remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('deleteq')),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('no'))), TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('yes')))],
      ),
    );
    if (ok != true) return;
    try {
      await widget.shop.api.call('DELETE', '${widget.shop.base}/lite/products/$pid');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Widget label(String s) => Padding(padding: const EdgeInsets.only(left: 4, bottom: 8, top: 16), child: Text(s, style: const TextStyle(color: mut, fontSize: 14)));

  Widget chip(String s, bool on, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(color: on ? lime : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? ink : line, width: on ? 1.6 : 1.2)),
          child: Text(s == 'Free' ? 'Free of size' : s, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      );

  Widget photoBox(Widget child, VoidCallback? onX) => Stack(children: [
        Container(width: 96, height: 96, margin: const EdgeInsets.only(right: 10), decoration: BoxDecoration(color: const Color(0xFFEFEDE6), borderRadius: BorderRadius.circular(16)), clipBehavior: Clip.antiAlias, child: child),
        if (onX != null) Positioned(right: 14, top: 4, child: GestureDetector(onTap: onX, child: const CircleAvatar(radius: 13, backgroundColor: ink, child: Icon(Icons.close, size: 16, color: Colors.white)))),
      ]);

  @override
  Widget build(BuildContext context) {
    final photoCount = existing.length + fresh.length;
    return UnsavedGuard(dirty: _dirty, onSave: save, child: Scaffold(
      appBar: AppBar(

        title: Text(pid == null ? t('addproduct') : t('editproduct')),
        actions: [if (_dirty) unsavedChip, if (pid != null) IconButton(onPressed: busy ? null : remove, icon: const Icon(Icons.delete_outline_rounded), tooltip: t('delete'))],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
        if (photoCount == 0)
          GestureDetector(
            onTap: addPhoto,
            child: Container(
              height: 150,
              decoration: BoxDecoration(color: const Color(0xFFEFEDE6), borderRadius: BorderRadius.circular(22)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.add_a_photo_outlined, size: 32, color: mut), const SizedBox(height: 8), Text(t('addphoto'), style: const TextStyle(color: mut, fontSize: 16, fontWeight: FontWeight.w600))]),
            ),
          )
        else
          SizedBox(
            height: 100,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final im in existing) photoBox(Image.network((im as Map)['thumb_url'] as String, fit: BoxFit.cover), () => removeExisting(im)),
              for (var i = 0; i < fresh.length; i++) photoBox(Image.memory(fresh[i], fit: BoxFit.cover), () => setState(() { fresh.removeAt(i); mark(); })),
              if (photoCount < 6) GestureDetector(onTap: addPhoto, child: Container(width: 96, height: 96, decoration: BoxDecoration(border: Border.all(color: line, width: 1.5), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.add, size: 32, color: mut))),
            ]),
          ),
        label(t('name')),
        TextField(key: const Key('f_title'), controller: title, style: const TextStyle(fontSize: 17), maxLength: 100, onChanged: (_) { if (badF == 'title') setState(() => badF = null); }, decoration: badFieldDec(badF == 'title'), buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(t('colourhint'), style: const TextStyle(color: mut, fontSize: 14))),
        label(t('price')),
        TextField(key: const Key('f_price'), controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(fontSize: 17), onChanged: (_) { if (badF == 'price') setState(() => badF = null); }, decoration: badFieldDec(badF == 'price')),
        label(t('offer')),
        TextField(key: const Key('f_offer'), controller: offer, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(fontSize: 17), onChanged: (_) { if (badF == 'offer') setState(() => badF = null); }, decoration: badFieldDec(badF == 'offer', hintText: t('offerhint'))),
        label(t('stock')),
        TextField(controller: stock, keyboardType: TextInputType.number, style: const TextStyle(fontSize: 17), onChanged: (_) { if (badF == 'stock') setState(() => badF = null); }, decoration: badFieldDec(badF == 'stock', hintText: t('stockhint'))),
        label(t('sizes')),
        Wrap(spacing: 10, runSpacing: 10, children: [for (final s in _sizeChoices) chip(s, sizes.contains(s), () => setState(() { sizes.contains(s) ? sizes.remove(s) : sizes.add(s); mark(); }))]),
        label(t('category')),
        Wrap(spacing: 10, runSpacing: 10, children: [
          chip(t('none'), catId == null, () => setState(() { catId = null; mark(); })),
          for (final c in cats) chip('${(c as Map)['name']}', catId == c['id'], () => setState(() { catId = c['id'] as String; mark(); })),
        ]),
        if (catId != null) Align(alignment: Alignment.centerLeft, child: TextButton.icon(
          key: const Key('del_cat'),
          onPressed: deleteCat,
          icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFC25B5B)),
          label: Text(t('delcat'), style: const TextStyle(color: Color(0xFFC25B5B), fontSize: 14, fontWeight: FontWeight.w600)),
        )),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: TextField(controller: newCat, style: const TextStyle(fontSize: 16), decoration: InputDecoration(hintText: t('newcat')), maxLength: 30, buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null)),
          const SizedBox(width: 10),
          SizedBox(width: 56, height: 56, child: Material(color: ink, borderRadius: BorderRadius.circular(16), child: InkWell(borderRadius: BorderRadius.circular(16), onTap: makeCat, child: const Icon(Icons.add, color: Colors.white)))),
        ]),
        const SizedBox(height: 14),
        Card1(pad: 6, child: SwitchListTile(value: soldOut, onChanged: (v) => setState(() { soldOut = v; mark(); }), title: Text(t('soldout'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)), activeThumbColor: ink, activeTrackColor: lime)),
        Big(t('save'), save, busy: busy),
        if (pid != null) Padding(padding: const EdgeInsets.only(top: 12), child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56), foregroundColor: ink, side: const BorderSide(color: line)),
          onPressed: () async {
            final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ProductEdit(widget.shop, widget.product, copy: true)));
            if (ok == true && context.mounted) Navigator.pop(context, true);
          },
          icon: const Icon(Icons.copy_outlined), label: Text(t('dup'), style: const TextStyle(fontSize: 16)))),
      ]),
    ));
  }
}

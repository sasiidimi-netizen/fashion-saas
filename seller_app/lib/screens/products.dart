import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

class ProductsTab extends StatefulWidget {
  const ProductsTab(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<ProductsTab> createState() => _ProductsState();
}

class _ProductsState extends State<ProductsTab> {
  String filter = 'all';
  final search = TextEditingController();
  List items = [];
  bool loading = true;
  String? err;
  Ctx get c => widget.ctx;
  static const chips = [['all', 'All'], ['active', 'Active'], ['draft', 'Draft'], ['out', 'Out of stock'], ['low', 'Low stock'], ['archived', 'Archived']];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    final qs = <String>[if (['active', 'draft', 'archived'].contains(filter)) 'status=$filter', if (search.text.trim().isNotEmpty) 'q=${Uri.encodeQueryComponent(search.text.trim())}'];
    try {
      final r = await c.api.call('GET', '${c.base}/products${qs.isEmpty ? '' : '?${qs.join('&')}'}');
      if (mounted) setState(() { items = r['products'] as List; err = null; loading = false; });
    } catch (e) { if (mounted) setState(() { err = friendly(e); loading = false; }); }
  }

  List get shown => items.where((p) {
        final a = (p['available'] ?? 0) as int, vc = (p['variant_count'] ?? 0) as int;
        if (filter == 'out') return vc > 0 && a <= 0 && p['status'] != 'archived';
        if (filter == 'low') return vc > 0 && a > 0 && a <= 5;
        return true;
      }).toList();

  Future<void> add() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => NewProductScreen(c)));
    load();
  }

  @override
  Widget build(BuildContext context) {
    final list = shown;
    return Scaffold(
      appBar: AppBar(title: const Text('Products', style: T.title), toolbarHeight: 60),
      floatingActionButton: items.isEmpty && !loading ? null : FloatingActionButton.extended(onPressed: add, icon: const Icon(Icons.add_rounded), label: const Text('Add product')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s8), child: TextField(
          controller: search, textInputAction: TextInputAction.search, onSubmitted: (_) { setState(() => loading = true); load(); },
          decoration: InputDecoration(hintText: 'Search products', prefixIcon: const Icon(Icons.search_rounded, color: T.text2),
              suffixIcon: search.text.isEmpty ? null : IconButton(tooltip: 'Clear search', icon: const Icon(Icons.close_rounded), onPressed: () { search.clear(); setState(() => loading = true); load(); }),
              contentPadding: const EdgeInsets.symmetric(vertical: 12)), onChanged: (_) => setState(() {}))),
        SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: T.inset, vertical: T.s4), children: [
          for (final x in chips) Padding(padding: const EdgeInsets.only(right: T.s8), child: ChoiceChip(label: Text(x[1]), selected: filter == x[0],
              onSelected: (_) { setState(() { filter = x[0]; loading = true; }); load(); }))])),
        Expanded(child: loading ? const ListSkeleton()
            : err != null ? ErrorState(err!, onRetry: () { setState(() => loading = true); load(); })
            : RefreshIndicator(color: T.primary, onRefresh: load, child: list.isEmpty
                ? ListView(children: [SizedBox(height: 420, child: items.isEmpty && filter == 'all' && search.text.isEmpty
                    ? EmptyState(icon: Icons.checkroom_outlined, title: 'Add your first product', body: 'Add a photo, a price and your sizes. Then publish your store to start selling.', cta: 'Add product', onCta: add)
                    : const EmptyState(icon: Icons.search_off_rounded, title: 'No products found', body: 'Try another filter or search.'))])
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, 96), itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: T.s8),
                    itemBuilder: (_, i) {
                      final p = list[i] as Map;
                      final a = (p['available'] ?? 0) as int, vc = (p['variant_count'] ?? 0) as int;
                      return AppCard(padding: const EdgeInsets.all(T.s12), onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => ProductScreen(c, p['id']))); load(); },
                          child: Row(children: [
                            PhotoThumb(p['image_url'] as String?, size: 64),
                            const SizedBox(width: T.s12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${p['title']}', style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 2),
                              Text(rupees(int.parse('${p['price_paise']}')), style: T.body),
                              const SizedBox(height: 6),
                              Wrap(spacing: 6, runSpacing: 4, children: [
                                p['status'] == 'active' ? const Pill('Active', tone: Tone.success, icon: Icons.check_rounded) : p['status'] == 'draft' ? const Pill('Draft', tone: Tone.neutral, icon: Icons.edit_outlined) : const Pill('Archived', tone: Tone.neutral, icon: Icons.archive_outlined),
                                if (vc == 0) const Pill('No sizes', tone: Tone.warning, icon: Icons.straighten_rounded)
                                else if (a <= 0) const Pill('Out of stock', tone: Tone.error, icon: Icons.remove_shopping_cart_outlined)
                                else Pill('$a in stock', tone: a <= 5 ? Tone.warning : Tone.neutral, icon: a <= 5 ? Icons.warning_amber_rounded : Icons.inventory_2_outlined),
                              ]),
                            ])),
                            const Icon(Icons.chevron_right_rounded, color: T.muted),
                          ]));
                    }))),
      ]),
    );
  }
}

class NewProductScreen extends StatefulWidget {
  const NewProductScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<NewProductScreen> createState() => _NewProductState();
}

class _NewProductState extends State<NewProductScreen> {
  final t = TextEditingController(), d = TextEditingController(), p = TextEditingController();
  bool active = true, busy = false;
  String? err;

  Future<void> save() async {
    final paise = parseRupees(p.text);
    if (t.text.trim().isEmpty) return setState(() => err = 'Enter a product name.');
    if (paise == null || paise <= 0) return setState(() => err = 'Enter a valid price in rupees.');
    setState(() { busy = true; err = null; });
    try {
      final r = await widget.ctx.api.call('POST', '${widget.ctx.base}/products', {'title': t.text.trim(), 'description': d.text.trim(), 'price_paise': paise, 'status': active ? 'active' : 'draft'});
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ProductScreen(widget.ctx, r['id'], justCreated: true)));
    } catch (e) { setState(() { busy = false; err = friendly(e); }); }
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: 'New product',
        action: FilledButton(onPressed: busy ? null : save, child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Text('Save and add photos')),
        children: [
          const SizedBox(height: T.s8),
          TextField(controller: t, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Product name')),
          const SizedBox(height: T.s12),
          TextField(controller: d, maxLines: 4, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Description', alignLabelWithHint: true)),
          const SizedBox(height: T.s12),
          TextField(controller: p, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price', prefixText: '₹ ')),
          const SizedBox(height: T.s16),
          AppCard(padding: const EdgeInsets.fromLTRB(T.s16, T.s4, T.s8, T.s4), child: SwitchListTile(contentPadding: EdgeInsets.zero, value: active, onChanged: (v) => setState(() => active = v),
              title: const Text('Visible in store', style: T.bodyStrong), subtitle: Text(active ? 'Customers can see and buy this once your store is live.' : 'Saved as a draft. Only you can see it.', style: T.caption))),
          if (err != null) Padding(padding: const EdgeInsets.only(top: T.s16), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline_rounded, size: 18, color: T.error), const SizedBox(width: 8), Expanded(child: Text(err!, style: T.bodySmall.copyWith(color: T.error)))])),
        ],
      );
}

class ProductScreen extends StatefulWidget {
  const ProductScreen(this.ctx, this.id, {super.key, this.justCreated = false});
  final Ctx ctx;
  final String id;
  final bool justCreated;
  @override
  State<ProductScreen> createState() => _ProductState();
}

class _ProductState extends State<ProductScreen> {
  Map? p;
  List images = [];
  String? err;
  bool uploading = false;
  Ctx get c => widget.ctx;
  String get path => '${c.base}/products/${widget.id}';

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final r = await c.api.call('GET', path);
      final im = await c.api.call('GET', '$path/images');
      if (mounted) setState(() { p = r; images = im['images'] as List; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> addPhoto(ImageSource src) async {
    try {
      final f = await ImagePicker().pickImage(source: src, maxWidth: 2000, imageQuality: 85);
      if (f == null) return;
      final Uint8List bytes = await f.readAsBytes();
      setState(() => uploading = true);
      await c.api.upload('$path/images', bytes, 'image/jpeg');
      if (mounted) toast(context, 'Photo added');
      await load();
    } catch (e) {
      if (mounted) toast(context, friendly(e));
    }
    if (mounted) setState(() => uploading = false);
  }

  void photoSheet() => showModalBottomSheet(context: context, showDragHandle: true, builder: (x) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from gallery'), onTap: () { Navigator.pop(x); addPhoto(ImageSource.gallery); }),
        ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () { Navigator.pop(x); addPhoto(ImageSource.camera); }),
        const SizedBox(height: T.s8),
      ])));

  void imageActions(Map im, int index) => showModalBottomSheet(context: context, showDragHandle: true, builder: (x) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (index != 0) ListTile(leading: const Icon(Icons.star_outline_rounded), title: const Text('Make main photo'), onTap: () async {
          Navigator.pop(x);
          final r = await guard(context, () => c.api.call('POST', '$path/images/${im['id']}/primary'));
          if (r != null) load();
        }),
        ListTile(leading: const Icon(Icons.delete_outline_rounded, color: T.error), title: const Text('Remove photo', style: TextStyle(color: T.error)), onTap: () async {
          Navigator.pop(x);
          final ok = await confirmSheet(context, title: 'Remove this photo?', body: 'It will no longer show on your store.', confirm: 'Remove photo', destructive: true);
          if (!ok || !mounted) return;
          final r = await guard(context, () => c.api.call('DELETE', '$path/images/${im['id']}'));
          if (r != null) load();
        }),
        const SizedBox(height: T.s8),
      ])));

  Future<int?> askQty(String title) async {
    final ctl = TextEditingController(text: '1');
    final v = await showDialog<int>(context: context, builder: (x) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctl, keyboardType: TextInputType.number, autofocus: true, decoration: const InputDecoration(labelText: 'Quantity')),
      actions: [TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(x, int.tryParse(ctl.text)), child: const Text('Done'))]));
    return (v == null || v < 1 || v > 100000) ? null : v;
  }

  Future<void> adjust(Map v, int sign) async {
    final n = await askQty(sign > 0 ? 'Add stock' : 'Remove stock');
    if (n == null || !mounted) return;
    final r = await guard(context, () => c.api.call('POST', '${c.base}/variants/${v['id']}/stock', {'delta': sign * n, 'reason': sign > 0 ? 'restock' : 'correction'}));
    if (r != null) load();
  }

  Future<void> addVariant() async {
    final sku = TextEditingController(), size = TextEditingController(), col = TextEditingController(), q = TextEditingController(text: '0');
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (x) => Padding(
      padding: EdgeInsets.fromLTRB(T.inset, 0, T.inset, MediaQuery.of(x).viewInsets.bottom + T.s20),
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Add size or colour', style: T.section), const SizedBox(height: T.s16),
        Row(children: [
          Expanded(child: TextField(controller: size, decoration: const InputDecoration(labelText: 'Size', hintText: 'M'))), const SizedBox(width: T.s12),
          Expanded(child: TextField(controller: col, decoration: const InputDecoration(labelText: 'Colour', hintText: 'Black')))]),
        const SizedBox(height: T.s12),
        Row(children: [
          Expanded(child: TextField(controller: sku, decoration: const InputDecoration(labelText: 'SKU', hintText: 'KUR-M-BLK'))), const SizedBox(width: T.s12),
          Expanded(child: TextField(controller: q, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stock')))]),
        const SizedBox(height: T.s20),
        FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('Add')),
      ])),
    ));
    if (ok != true || !mounted) return;
    if (sku.text.trim().isEmpty) { toast(context, 'Enter a SKU, a short code for this item.'); return; }
    final r = await guard(context, () => c.api.call('POST', '$path/variants', {'sku': sku.text.trim(), 'size': size.text.trim(), 'colour': col.text.trim(), 'initial_stock': int.tryParse(q.text) ?? 0}));
    if (r != null) load();
  }

  Future<void> toggle() async {
    final d = p!;
    final r = await guard(context, () => c.api.call('PATCH', path, {'version': d['version'], 'status': d['status'] == 'active' ? 'draft' : 'active'}));
    if (r != null) load();
  }

  @override
  Widget build(BuildContext context) {
    final d = p;
    if (d == null) return Scaffold(appBar: AppBar(), body: err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton(rows: 4));
    final vs = d['variants'] as List;
    return Scaffold(
      appBar: AppBar(title: const Text('Product')),
      body: SafeArea(child: Column(children: [
        Expanded(child: RefreshIndicator(color: T.primary, onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s4, T.inset, T.s24), children: [
          Text('${d['title']}', style: T.title),
          const SizedBox(height: 4),
          Text(rupees(int.parse('${d['price_paise']}')), style: T.section.copyWith(fontWeight: FontWeight.w500)),
          if ((d['description'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: T.s8), child: Text('${d['description']}', style: T.bodySmall)),
          const SectionTitle('Photos'),
          SizedBox(height: 112, child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i < images.length; i++) Padding(padding: const EdgeInsets.only(right: T.s8), child: GestureDetector(
              onTap: () => imageActions(images[i] as Map, i),
              child: Stack(children: [
                PhotoThumb(images[i]['url'] as String, size: 112, radius: 14),
                if (i == 0) const Positioned(left: 6, top: 6, child: Pill('Main', tone: Tone.primary, icon: Icons.star_rounded)),
              ]))),
            if (images.length < 10) InkWell(onTap: uploading ? null : photoSheet, borderRadius: BorderRadius.circular(14), child: Container(width: 112, height: 112,
              decoration: BoxDecoration(color: T.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: T.border)),
              child: uploading ? const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.primary)))
                  : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_a_photo_outlined, color: T.primary), SizedBox(height: 6), Text('Add photo', style: T.caption)]))),
          ])),
          if (images.isEmpty) const Padding(padding: EdgeInsets.only(top: T.s8), child: Text('Products with photos sell better. The first photo is the main one.', style: T.caption)),
          const SizedBox(height: T.s16),
          AppCard(padding: const EdgeInsets.fromLTRB(T.s16, T.s4, T.s8, T.s4), child: SwitchListTile(contentPadding: EdgeInsets.zero, value: d['status'] == 'active', onChanged: (_) => toggle(),
              title: const Text('Visible in store', style: T.bodyStrong), subtitle: Text(d['status'] == 'active' ? 'Customers can buy this.' : 'Hidden from customers.', style: T.caption))),
          SectionTitle('Sizes and stock', action: 'Add', onAction: addVariant),
          if (vs.isEmpty) AppCard(child: Column(children: [
            const Text('No sizes yet', style: T.bodyStrong), const SizedBox(height: 4),
            const Text('Add at least one size or colour with stock so customers can order.', style: T.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: T.s12), OutlinedButton.icon(onPressed: addVariant, icon: const Icon(Icons.add_rounded), label: const Text('Add size')),
          ]))
          else AppCard(padding: EdgeInsets.zero, child: Column(children: [
            for (var i = 0; i < vs.length; i++) ...[if (i > 0) const Divider(), _variant(vs[i] as Map)]])),
          if (vs.isNotEmpty) const Padding(padding: EdgeInsets.only(top: T.s8), child: Text('Tap a size to see its stock history.', style: T.caption)),
        ]))),
      ])),
    );
  }

  Widget _variant(Map v) {
    final avail = (v['on_hand'] as int) - (v['reserved'] as int);
    final label = [v['size'], v['colour']].where((x) => '$x'.isNotEmpty).join(' · ');
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LedgerScreen(c, v['id'], '${v['sku']}'))),
      child: Padding(padding: const EdgeInsets.fromLTRB(T.s16, T.s8, T.s8, T.s8), child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label.isEmpty ? '${v['sku']}' : label, style: T.bodyStrong),
          Text('SKU ${v['sku']}', style: T.caption),
          const SizedBox(height: 4),
          Row(children: [
            avail <= 0 ? const Pill('Out of stock', tone: Tone.error, icon: Icons.remove_shopping_cart_outlined) : Pill('$avail available', tone: avail <= 3 ? Tone.warning : Tone.success),
            if ((v['reserved'] as int) > 0) Padding(padding: const EdgeInsets.only(left: 6), child: Text('${v['reserved']} reserved', style: T.caption)),
          ]),
        ])),
        IconButton(tooltip: 'Remove stock', onPressed: () => adjust(v, -1), icon: const Icon(Icons.remove_circle_outline_rounded, color: T.text2)),
        IconButton(tooltip: 'Add stock', onPressed: () => adjust(v, 1), icon: const Icon(Icons.add_circle_outline_rounded, color: T.primary)),
      ])),
    );
  }
}

class LedgerScreen extends StatelessWidget {
  const LedgerScreen(this.ctx, this.vid, this.sku, {super.key});
  final Ctx ctx;
  final String vid, sku;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Stock history  ·  $sku')),
        body: FutureBuilder(future: ctx.api.call('GET', '${ctx.base}/variants/$vid/ledger'), builder: (c, s) {
          if (s.hasError) return ErrorState(friendly(s.error!), onRetry: () {});
          if (!s.hasData) return const ListSkeleton(rows: 5);
          final e = (s.data as Map)['entries'] as List;
          if (e.isEmpty) return const EmptyState(icon: Icons.history_rounded, title: 'No movements yet', body: 'Every stock change is recorded here.');
          return ListView.separated(padding: const EdgeInsets.all(T.inset), itemCount: e.length, separatorBuilder: (_, __) => const SizedBox(height: T.s8), itemBuilder: (_, i) {
            final x = e[i] as Map; final dlt = x['delta'] as int;
            return AppCard(padding: const EdgeInsets.all(T.s12), child: Row(children: [
              Container(width: 40, height: 40, alignment: Alignment.center, decoration: BoxDecoration(color: dlt > 0 ? toneBg(Tone.success) : toneBg(Tone.warning), borderRadius: BorderRadius.circular(12)),
                  child: Text('${dlt > 0 ? '+' : ''}$dlt', style: T.bodyStrong.copyWith(color: dlt > 0 ? T.success : T.warning))),
              const SizedBox(width: T.s12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x['reason']}'.replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase()), style: T.bodyStrong), Text(shortDate('${x['at']}'), style: T.caption)])),
              Text('Balance ${x['balance_after']}', style: T.bodySmall),
            ]));
          });
        }),
      );
}

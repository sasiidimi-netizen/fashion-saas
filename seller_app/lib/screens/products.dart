import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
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
  String sort = 'newest';
  bool grid = true;
  final search = TextEditingController();
  List items = [];
  bool loading = true;
  String? err;
  final sel = <String>{};
  Ctx get c => widget.ctx;
  static const chips = [['all', 'All'], ['active', 'Active'], ['draft', 'Draft'], ['out', 'Out of stock'], ['low', 'Low stock'], ['archived', 'Archived']];
  static const sorts = [['newest', 'Newest first'], ['name', 'Name A-Z'], ['sales', 'Best selling'], ['stock', 'Most stock']];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    final qs = <String>['sort=$sort', if (['active', 'draft', 'archived'].contains(filter)) 'status=$filter', if (search.text.trim().isNotEmpty) 'q=${Uri.encodeQueryComponent(search.text.trim())}'];
    try {
      final r = await c.api.call('GET', '${c.base}/products?${qs.join('&')}');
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

  void toggleSel(String id) => setState(() { sel.contains(id) ? sel.remove(id) : sel.add(id); });

  /// Grid tile: square photo with soft placeholder, title, tabular price, stock pill.
  Widget _gridTile(Map p, bool selecting, void Function(Map) open) {
    final id = '${p['id']}';
    final a = (p['available'] ?? 0) as int, vc = (p['variant_count'] ?? 0) as int;
    final url = p['image_url'] as String?;
    final small = url == null ? null : url.replaceFirst('/image/upload/', '/image/upload/c_fill,w_540,h_540,f_auto,q_auto/');
    final ph = Container(color: T.surfaceSoft, child: Center(child: Icon(Icons.checkroom_outlined, size: 40, color: T.ink.withValues(alpha: 0.4))));
    return AppCard(padding: EdgeInsets.zero, onTap: () => open(p), onLongPress: () => toggleSel(id),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            AspectRatio(aspectRatio: 1, child: SizedBox.expand(child: url == null ? ph : Image(image: photoProvider(small!), fit: BoxFit.cover,
                loadingBuilder: (c, w, pr) => pr == null ? w : ph, errorBuilder: (c, e, s) => ph))),
            if (selecting) Positioned(top: 8, right: 8, child: CircleAvatar(radius: 12, backgroundColor: T.surface,
                child: Icon(sel.contains(id) ? Icons.check_circle_rounded : Icons.circle_outlined, size: 20, color: sel.contains(id) ? T.ink : T.muted)))
            else if (p['featured'] == true) const Positioned(top: 8, right: 8, child: CircleAvatar(radius: 12, backgroundColor: T.surface,
                child: Icon(Icons.star_rounded, size: 16, color: T.warning))),
          ]),
          Padding(padding: const EdgeInsets.fromLTRB(10, 8, 10, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${p['title']}', style: T.cardTitle.copyWith(fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(rupees(int.parse('${p['price_paise']}')), style: T.bodyStrong),
            const SizedBox(height: 6),
            if (p['status'] != 'active') Pill(p['status'] == 'draft' ? 'Draft' : 'Archived', tone: Tone.neutral, icon: p['status'] == 'draft' ? Icons.edit_outlined : Icons.archive_outlined)
            else if (vc == 0) const Pill('No sizes', tone: Tone.warning, icon: Icons.straighten_rounded)
            else if (a <= 0) const Pill('Out of stock', tone: Tone.error, icon: Icons.remove_shopping_cart_outlined)
            else Pill('$a in stock', tone: a <= 5 ? Tone.warning : Tone.neutral, icon: a <= 5 ? Icons.warning_amber_rounded : Icons.inventory_2_outlined),
          ])),
        ]));
  }

  // 5.5: multi-select bulk actions with an explicit preview of what will change.
  Future<void> bulkSheet() async {
    final action = await showModalBottomSheet<String>(context: context, showDragHandle: true, builder: (x) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.publish_rounded), title: const Text('Publish'), subtitle: Text('${sel.length} products go live'), onTap: () => Navigator.pop(x, 'publish')),
      ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Move to draft'), onTap: () => Navigator.pop(x, 'draft')),
      ListTile(leading: const Icon(Icons.archive_outlined), title: const Text('Archive'), onTap: () => Navigator.pop(x, 'archive')),
      ListTile(leading: const Icon(Icons.category_outlined), title: const Text('Change category'), onTap: () => Navigator.pop(x, 'set_category')),
      ListTile(leading: const Icon(Icons.currency_rupee_rounded), title: const Text('Set price'), onTap: () => Navigator.pop(x, 'set_price_fixed')),
      ListTile(leading: const Icon(Icons.percent_rounded), title: const Text('Adjust price by %'), onTap: () => Navigator.pop(x, 'set_price_pct')),
      const SizedBox(height: T.s8),
    ])));
    if (action == null || !mounted) return;
    String? categoryId;
    int? fixedPrice;
    double? pct;
    if (action == 'set_category') {
      final cats = await guard(context, () => c.api.call('GET', '${c.base}/categories'));
      if (cats == null || !mounted) return;
      categoryId = await showModalBottomSheet<String>(context: context, showDragHandle: true, builder: (x) => SafeArea(child: ListView(shrinkWrap: true, children: [
        ListTile(leading: const Icon(Icons.remove_circle_outline), title: const Text('No category'), onTap: () => Navigator.pop(x, '')),
        for (final cat in (cats['categories'] as List)) ListTile(title: Text('${cat['name']}'), onTap: () => Navigator.pop(x, '${cat['id']}')),
      ])));
      if (categoryId == null || !mounted) return;
    }
    if (action == 'set_price_fixed' || action == 'set_price_pct') {
      final ctl = TextEditingController();
      final ok = await showDialog<bool>(context: context, builder: (x) => AlertDialog(
        title: Text(action == 'set_price_fixed' ? 'Set price for ${sel.length} products' : 'Adjust price by %'),
        content: TextField(controller: ctl, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: InputDecoration(labelText: action == 'set_price_fixed' ? 'New price' : 'Percent (e.g. 10 or -15)', prefixText: action == 'set_price_fixed' ? '₹ ' : null, suffixText: action == 'set_price_pct' ? '%' : null)),
        actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('Preview'))]));
      if (ok != true || !mounted) return;
      if (action == 'set_price_fixed') { fixedPrice = parseRupees(ctl.text); if (fixedPrice == null || fixedPrice <= 0) { toast(context, 'Enter a valid price.'); return; } }
      else { pct = double.tryParse(ctl.text.trim()); if (pct == null || pct <= -90 || pct > 500) { toast(context, 'Enter a percent between -90 and 500.'); return; } }
    }
    final body = <String, dynamic>{'product_ids': sel.toList(), 'action': action, 'preview': true,
      if (action == 'set_category') 'category_id': categoryId!.isEmpty ? null : categoryId,
      if (action == 'set_price_fixed') 'price_paise': fixedPrice,
      if (action == 'set_price_pct') 'pct': pct};
    final prev = await guard(context, () => c.api.call('POST', '${c.base}/products/bulk', body));
    if (prev == null || !mounted) return;
    final rows = prev['preview'] as List;
    String desc(Map r) {
      if (action == 'set_price_fixed' || action == 'set_price_pct') return '${rupees(r['from_price_paise'] as int)}  ->  ${rupees(r['to_price_paise'] as int)}';
      if (action == 'set_category') return 'Category changes';
      return '${r['from_status']}  ->  ${r['to_status']}';
    }
    final apply = await showDialog<bool>(context: context, builder: (x) => AlertDialog(
      title: Text('Apply to ${rows.length} products?'),
      content: SizedBox(width: 320, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final r in rows.take(10)) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${r['title']}: ${desc(r as Map)}', style: T.bodySmall)),
        if (rows.length > 10) Text('and ${rows.length - 10} more', style: T.caption),
      ]))),
      actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('Apply'))]));
    if (apply != true || !mounted) return;
    final r = await guard(context, () => c.api.call('POST', '${c.base}/products/bulk', {...body, 'preview': false}));
    if (r != null && mounted) { toast(context, 'Updated ${r['changed']} products'); setState(() { sel.clear(); loading = true; }); load(); }
  }

  @override
  Widget build(BuildContext context) {
    final list = shown;
    final selecting = sel.isNotEmpty;
    return Scaffold(
      appBar: selecting
          ? AppBar(toolbarHeight: 60, leading: IconButton(tooltip: 'Clear selection', icon: const Icon(Icons.close_rounded), onPressed: () => setState(sel.clear)),
              title: Text('${sel.length} selected', style: T.title),
              actions: [IconButton(tooltip: 'Select all shown', icon: const Icon(Icons.select_all_rounded), onPressed: () => setState(() { sel.addAll(list.map((p) => '${p['id']}')); })),
                IconButton(tooltip: 'Bulk actions', icon: const Icon(Icons.more_vert_rounded), onPressed: bulkSheet)])
          : AppBar(title: const Text('Products', style: T.title), toolbarHeight: 60, actions: [
              IconButton(tooltip: 'Import CSV', icon: const Icon(Icons.upload_file_rounded), onPressed: () async {
                final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ImportCsvScreen(c)));
                if (done == true) { setState(() => loading = true); load(); }
              }),
              IconButton(tooltip: grid ? 'Show as list' : 'Show as grid', icon: Icon(grid ? Icons.view_agenda_outlined : Icons.grid_view_rounded), onPressed: () => setState(() => grid = !grid)),
              PopupMenuButton<String>(tooltip: 'Sort', icon: const Icon(Icons.sort_rounded), initialValue: sort, onSelected: (v) { setState(() { sort = v; loading = true; }); load(); },
                  itemBuilder: (_) => [for (final x in sorts) PopupMenuItem(value: x[0], child: Row(children: [Icon(sort == x[0] ? Icons.radio_button_checked : Icons.radio_button_off, size: 18, color: sort == x[0] ? T.primary : T.muted), const SizedBox(width: 10), Text(x[1])]))]),
            ]),
      floatingActionButton: items.isEmpty && !loading || selecting ? null : FloatingActionButton.extended(onPressed: add, icon: const Icon(Icons.add_rounded), label: const Text('Add product')),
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
                : LayoutBuilder(builder: (_, cons) {
                    final useGrid = grid && cons.maxWidth + T.inset * 2 >= 360;
                    void open(Map p) async {
                      final id = '${p['id']}';
                      if (selecting) { toggleSel(id); return; }
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => ProductScreen(c, id))); load();
                    }
                    if (useGrid) {
                      // Larger text needs taller tiles, or the card overflows.
                      final ratio = MediaQuery.textScalerOf(context).scale(10) > 12 ? 0.56 : 0.63;
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, 96),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: T.s12, crossAxisSpacing: T.s12, childAspectRatio: ratio),
                        itemCount: list.length,
                        itemBuilder: (_, i) => _gridTile(list[i] as Map, selecting, open),
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, 96), itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: T.s8),
                      itemBuilder: (_, i) {
                        final p = list[i] as Map;
                        final id = '${p['id']}';
                        final a = (p['available'] ?? 0) as int, vc = (p['variant_count'] ?? 0) as int;
                        return AppCard(padding: const EdgeInsets.all(T.s12),
                            onTap: () => open(p),
                            onLongPress: () => toggleSel(id),
                            child: Row(children: [
                              if (selecting) Padding(padding: const EdgeInsets.only(right: T.s8), child: Icon(sel.contains(id) ? Icons.check_circle_rounded : Icons.circle_outlined, color: sel.contains(id) ? T.primary : T.muted)),
                              PhotoThumb(p['image_url'] as String?, size: 64),
                              const SizedBox(width: T.s12),
                              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  Expanded(child: Text('${p['title']}', style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis)),
                                  if (p['featured'] == true) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.star_rounded, size: 16, color: T.warning)),
                                ]),
                                const SizedBox(height: 2),
                                Text(rupees(int.parse('${p['price_paise']}')), style: T.body),
                                const SizedBox(height: 6),
                                Wrap(spacing: 6, runSpacing: 4, children: [
                                  p['status'] == 'active' ? const Pill('Active', tone: Tone.success, icon: Icons.check_rounded) : p['status'] == 'draft' ? const Pill('Draft', tone: Tone.neutral, icon: Icons.edit_outlined) : const Pill('Archived', tone: Tone.neutral, icon: Icons.archive_outlined),
                                  if (vc == 0) const Pill('No sizes', tone: Tone.warning, icon: Icons.straighten_rounded)
                                  else if (a <= 0) const Pill('Out of stock', tone: Tone.error, icon: Icons.remove_shopping_cart_outlined)
                                  else Pill('$a in stock', tone: a <= 5 ? Tone.warning : Tone.neutral, icon: a <= 5 ? Icons.warning_amber_rounded : Icons.inventory_2_outlined),
                                ]),
                                const SizedBox(height: 4),
                                Text('$vc variant${vc == 1 ? '' : 's'}  ·  Updated ${shortDate('${p['updated_at']}')}', style: T.caption),
                              ])),
                              const Icon(Icons.chevron_right_rounded, color: T.muted),
                            ]));
                      });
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
        action: FilledButton(onPressed: busy ? null : save, child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.signalInk)) : const Text('Save and add photos')),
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

  // 5.9: share the exact product page link (preserves the public URL), with a QR option.
  Future<void> shareProduct() async {
    final url = '${c.publicUrl}/p/${widget.id}';
    showModalBottomSheet(context: context, showDragHandle: true, builder: (x) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.copy_rounded), title: const Text('Copy product link'), onTap: () async {
        Navigator.pop(x); await Clipboard.setData(ClipboardData(text: url));
        if (mounted) toast(context, 'Product link copied');
      }),
      ListTile(leading: const Icon(Icons.share_rounded), title: const Text('Share'), onTap: () { Navigator.pop(x); Share.share('${p!['title']} at ${c.store['name']}: $url'); }),
      ListTile(leading: const Icon(Icons.qr_code_rounded), title: const Text('QR code'), onTap: () {
        Navigator.pop(x);
        showDialog(context: context, builder: (y) => AlertDialog(title: const Text('Product QR code'),
          content: SizedBox(width: 240, height: 240, child: Center(child: QrImageView(data: url, size: 220))),
          actions: [TextButton(onPressed: () => Navigator.pop(y), child: const Text('Close'))]));
      }),
      const SizedBox(height: T.s8),
    ])));
  }

  // 5.5G: exact customer-page preview with readiness warnings.
  Future<void> preview() async {
    final r = await guard(context, () => c.api.call('GET', '$path/preview'));
    if (r == null || !mounted) return;
    final w = (r['warnings'] as List).cast<String>();
    showModalBottomSheet(context: context, showDragHandle: true, builder: (x) => SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Customer page preview', style: T.section), const SizedBox(height: T.s8),
        Text('${(r['images'] as List).length} photos  ·  ${(r['variants'] as List).length} variants  ·  ${rupees(int.parse('${r['product']['price_paise']}'))}', style: T.bodySmall),
        const SizedBox(height: T.s12),
        if (w.isEmpty) const Row(children: [Icon(Icons.check_circle_outline_rounded, color: T.success, size: 20), SizedBox(width: 8), Expanded(child: Text('Ready for customers. No warnings.', style: T.body))])
        else ...[const Text('Fix these before this product sells well:', style: T.bodyStrong), const SizedBox(height: T.s8),
          for (final m in w) Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.warning_amber_rounded, size: 18, color: T.warning), const SizedBox(width: 8), Expanded(child: Text(m, style: T.bodySmall))]))],
      ]))));
  }

  Future<void> editRelated() async {
    final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => RelatedScreen(c, widget.id)));
    if (done == true) load();
  }

  Future<void> editVariant(Map v) async {
    final sku = TextEditingController(text: '${v['sku']}');
    final price = TextEditingController(text: v['price_paise'] == null ? '' : (int.parse('${v['price_paise']}') / 100).toStringAsFixed(0));
    final bar = TextEditingController(text: '${v['barcode'] ?? ''}');
    final thr = TextEditingController(text: '${v['low_stock_threshold'] ?? 5}');
    final wt = TextEditingController(text: v['weight_g'] == null ? '' : '${v['weight_g']}');
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (x) => Padding(
      padding: EdgeInsets.fromLTRB(T.inset, 0, T.inset, MediaQuery.of(x).viewInsets.bottom + T.s20),
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Edit ${[v['size'], v['colour']].where((y) => '$y'.isNotEmpty).join(' · ')}', style: T.section), const SizedBox(height: T.s16),
        TextField(controller: sku, decoration: const InputDecoration(labelText: 'SKU')),
        const SizedBox(height: T.s12),
        TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price override', hintText: 'Blank = use product price', prefixText: '₹ ')),
        const SizedBox(height: T.s12),
        Row(children: [
          Expanded(child: TextField(controller: thr, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Low stock alert at'))), const SizedBox(width: T.s12),
          Expanded(child: TextField(controller: wt, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (g)')))]),
        const SizedBox(height: T.s12),
        TextField(controller: bar, decoration: const InputDecoration(labelText: 'Barcode', hintText: 'Optional')),
        const SizedBox(height: T.s20),
        FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('Save')),
      ]))));
    if (ok != true || !mounted) return;
    if (sku.text.trim().isEmpty) { toast(context, 'SKU cannot be empty.'); return; }
    final pr = price.text.trim().isEmpty ? null : parseRupees(price.text);
    final r = await guard(context, () => c.api.call('PATCH', '${c.base}/variants/${v['id']}', {
      'sku': sku.text.trim(), 'price_paise': pr, 'barcode': bar.text.trim(),
      'low_stock_threshold': int.tryParse(thr.text.trim()) ?? 5,
      'weight_g': wt.text.trim().isEmpty ? null : int.tryParse(wt.text.trim()),
    }));
    if (r != null) { toast(context, 'Variant saved'); load(); }
  }

  // 5.6: bulk price / stock updates across variants with a preview before applying.
  Future<void> bulkVariants() async {
    final vs = (p!['variants'] as List).cast<Map>();
    if (vs.isEmpty) return;
    final chosen = <String>{};
    final mode = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, builder: (x) => StatefulBuilder(builder: (x, ss) => SafeArea(child: Padding(
      padding: EdgeInsets.fromLTRB(T.inset, 0, T.inset, MediaQuery.of(x).viewInsets.bottom + T.s20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Bulk update variants', style: T.section), const SizedBox(height: T.s8),
        ConstrainedBox(constraints: const BoxConstraints(maxHeight: 320), child: ListView(shrinkWrap: true, children: [
          for (final v in vs) CheckboxListTile(contentPadding: EdgeInsets.zero, dense: true, value: chosen.contains('${v['id']}'),
            onChanged: (on) => ss(() => on == true ? chosen.add('${v['id']}') : chosen.remove('${v['id']}')),
            title: Text([v['size'], v['colour']].where((y) => '$y'.isNotEmpty).join(' · '), style: T.body), subtitle: Text('SKU ${v['sku']}', style: T.caption)),
        ])),
        const SizedBox(height: T.s8),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: chosen.isEmpty ? null : () => Navigator.pop(x, 'price'), icon: const Icon(Icons.currency_rupee_rounded, size: 18), label: const Text('Set price'))),
          const SizedBox(width: T.s12),
          Expanded(child: FilledButton.icon(onPressed: chosen.isEmpty ? null : () => Navigator.pop(x, 'stock'), icon: const Icon(Icons.inventory_2_outlined, size: 18), label: const Text('Adjust stock'))),
        ]),
      ])))));
    if (mode == null || !mounted || chosen.isEmpty) return;
    final ctl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (x) => AlertDialog(
      title: Text(mode == 'price' ? 'Set price' : 'Adjust stock'),
      content: TextField(controller: ctl, autofocus: true, keyboardType: const TextInputType.numberWithOptions(signed: true),
        decoration: InputDecoration(labelText: mode == 'price' ? 'New price (blank clears override)' : 'Change by (e.g. 10 or -3)', prefixText: mode == 'price' ? '₹ ' : null)),
      actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('Preview'))]));
    if (ok != true || !mounted) return;
    int? newPrice; int? delta;
    if (mode == 'price') { newPrice = ctl.text.trim().isEmpty ? null : parseRupees(ctl.text); if (ctl.text.trim().isNotEmpty && (newPrice == null || newPrice <= 0)) { toast(context, 'Enter a valid price.'); return; } }
    else { delta = int.tryParse(ctl.text.trim()); if (delta == null || delta == 0) { toast(context, 'Enter a non-zero number.'); return; } }
    final affected = vs.where((v) => chosen.contains('${v['id']}')).toList();
    String desc(Map v) {
      final label = [v['size'], v['colour']].where((y) => '$y'.isNotEmpty).join(' · ');
      if (mode == 'price') return '$label: ${v['price_paise'] == null ? 'product price' : rupees(int.parse('${v['price_paise']}'))}  ->  ${newPrice == null ? 'product price' : rupees(newPrice)}';
      final avail = (v['on_hand'] as int) - (v['reserved'] as int);
      return '$label: $avail  ->  ${avail + delta!}';
    }
    final apply = await showDialog<bool>(context: context, builder: (x) => AlertDialog(
      title: Text('Apply to ${affected.length} variants?'),
      content: SizedBox(width: 320, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final v in affected) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(desc(v), style: T.bodySmall))]))),
      actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('Apply'))]));
    if (apply != true || !mounted) return;
    var done = 0;
    for (final v in affected) {
      final r = await guard(context, () => mode == 'price'
          ? c.api.call('PATCH', '${c.base}/variants/${v['id']}', {'price_paise': newPrice})
          : c.api.call('POST', '${c.base}/variants/${v['id']}/stock', {'delta': delta, 'reason': delta! > 0 ? 'restock' : 'correction'}));
      if (r == null) return;
      done++;
    }
    if (mounted) { toast(context, 'Updated $done variants'); load(); }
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
      appBar: AppBar(title: const Text('Product'), actions: [
        IconButton(tooltip: 'Share product link', icon: const Icon(Icons.share_outlined), onPressed: () => shareProduct()),
        IconButton(tooltip: 'Preview as customer', icon: const Icon(Icons.visibility_outlined), onPressed: preview),
        IconButton(tooltip: 'Edit details', icon: const Icon(Icons.edit_outlined), onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => EditProductScreen(c, d)));
          load();
        }),
      ]),
      body: SafeArea(child: Column(children: [
        Expanded(child: RefreshIndicator(color: T.primary, onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s4, T.inset, T.s24), children: [
          Text('${d['title']}', style: T.title),
          const SizedBox(height: 4),
          Text(rupees(int.parse('${d['price_paise']}')), style: T.section.copyWith(fontWeight: FontWeight.w500)),
          if ((d['description'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: T.s8), child: Text('${d['description']}', style: T.bodySmall)),
          const SectionTitle('Photos'),
          SizedBox(height: 148, child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i < images.length; i++) Padding(padding: const EdgeInsets.only(right: T.s8), child: GestureDetector(
              onTap: () => imageActions(images[i] as Map, i),
              child: Stack(children: [
                PhotoThumb(images[i]['url'] as String, size: 148, radius: T.rThumb),
                if (i == 0) const Positioned(left: 6, top: 6, child: Pill('Main', tone: Tone.primary, icon: Icons.star_rounded)),
              ]))),
            if (images.length < 10) InkWell(onTap: uploading ? null : photoSheet, borderRadius: BorderRadius.circular(T.rThumb), child: Container(width: 148, height: 148,
              decoration: BoxDecoration(color: T.surface, borderRadius: BorderRadius.circular(T.rThumb), border: Border.all(color: T.line)),
              child: uploading ? const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.primary)))
                  : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_a_photo_outlined, color: T.primary), SizedBox(height: 6), Text('Add photo', style: T.caption)]))),
          ])),
          if (images.isEmpty) const Padding(padding: EdgeInsets.only(top: T.s8), child: Text('Products with photos sell better. The first photo is the main one.', style: T.caption)),
          const SizedBox(height: T.s16),
          AppCard(padding: const EdgeInsets.fromLTRB(T.s16, T.s4, T.s8, T.s4), child: SwitchListTile(contentPadding: EdgeInsets.zero, value: d['status'] == 'active', onChanged: (_) => toggle(),
              title: const Text('Visible in store', style: T.bodyStrong), subtitle: Text(d['status'] == 'active' ? 'Customers can buy this.' : 'Hidden from customers.', style: T.caption))),
          Padding(padding: const EdgeInsets.only(top: T.s24, bottom: T.s8), child: Row(children: [
            const Expanded(child: Text('Sizes and stock', style: T.section)),
            TextButton(onPressed: bulkVariants, child: const Text('Bulk')), TextButton(onPressed: addVariant, child: const Text('Add')),
          ])),
          if (vs.isEmpty) AppCard(child: Column(children: [
            const Text('No sizes yet', style: T.bodyStrong), const SizedBox(height: 4),
            const Text('Add at least one size or colour with stock so customers can order.', style: T.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: T.s12), OutlinedButton.icon(onPressed: addVariant, icon: const Icon(Icons.add_rounded), label: const Text('Add size')),
          ]))
          else AppCard(padding: EdgeInsets.zero, child: Column(children: [
            for (var i = 0; i < vs.length; i++) ...[if (i > 0) const Divider(), _variant(vs[i] as Map)]])),
          if (vs.isNotEmpty) const Padding(padding: EdgeInsets.only(top: T.s8), child: Text('Tap a size to see its stock history. Use the edit icon for SKU, price, barcode and alerts.', style: T.caption)),
          SectionTitle('You may also like', action: 'Edit', onAction: editRelated),
          RelatedChips(c, widget.id, refresh: p!['updated_at']),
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
          Text('SKU ${v['sku']}${(v['barcode'] ?? '').toString().isNotEmpty ? '  ·  ${v['barcode']}' : ''}  ·  Low stock alert at ${v['low_stock_threshold'] ?? 5}', style: T.caption),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            avail <= 0 ? const Pill('Out of stock', tone: Tone.error, icon: Icons.remove_shopping_cart_outlined) : Pill('$avail available', tone: avail <= 3 ? Tone.warning : Tone.success),
            if ((v['reserved'] as int) > 0) Text('${v['reserved']} reserved', style: T.caption),
          ]),
        ])),
        IconButton(tooltip: 'Edit variant', onPressed: () => editVariant(v), icon: const Icon(Icons.edit_outlined, color: T.text2)),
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

// 5.5: full product editor: identity, pricing with sale window, fashion details,
// merchandising (featured, SEO, publication schedule), custom attributes.
class EditProductScreen extends StatefulWidget {
  const EditProductScreen(this.ctx, this.p, {super.key});
  final Ctx ctx;
  final Map p;
  @override
  State<EditProductScreen> createState() => _EditProductState();
}

class _EditProductState extends State<EditProductScreen> {
  late final Map d = widget.p;
  late final title = TextEditingController(text: '${d['title']}');
  late final desc = TextEditingController(text: '${d['description'] ?? ''}');
  late final short = TextEditingController(text: '${d['short_description'] ?? ''}');
  late final brand = TextEditingController(text: '${d['brand'] ?? ''}');
  late final tags = TextEditingController(text: ((d['tags'] as List?) ?? []).join(', '));
  late final price = TextEditingController(text: (int.parse('${d['price_paise']}') / 100).toStringAsFixed(0));
  late final compare = TextEditingController(text: d['compare_at_paise'] == null ? '' : (int.parse('${d['compare_at_paise']}') / 100).toStringAsFixed(0));
  late final cost = TextEditingController(text: d['cost_price_paise'] == null ? '' : (int.parse('${d['cost_price_paise']}') / 100).toStringAsFixed(0));
  late final fit = TextEditingController(text: '${d['fit'] ?? ''}');
  late final fabric = TextEditingController(text: '${d['fabric'] ?? ''}');
  late final care = TextEditingController(text: '${d['care'] ?? ''}');
  late final seoTitle = TextEditingController(text: '${d['seo_title'] ?? ''}');
  late final seoDesc = TextEditingController(text: '${d['seo_description'] ?? ''}');
  late bool featured = d['featured'] == true;
  late String status = '${d['status']}';
  String? categoryId;
  List cats = [];
  DateTime? saleStart, saleEnd, pubAt, unpubAt;
  late List<List<TextEditingController>> attrs;
  bool busy = false;
  String? err;
  Ctx get c => widget.ctx;

  @override
  void initState() {
    super.initState();
    categoryId = d['category_id'] as String?;
    saleStart = DateTime.tryParse('${d['compare_at_start']}'); saleEnd = DateTime.tryParse('${d['compare_at_end']}');
    pubAt = DateTime.tryParse('${d['publish_at']}'); unpubAt = DateTime.tryParse('${d['unpublish_at']}');
    final raw = (d['attributes'] as Map?) ?? {};
    attrs = raw.isEmpty ? [] : [for (final e in raw.entries) [TextEditingController(text: '${e.key}'), TextEditingController(text: '${e.value}')]];
    c.api.call('GET', '${c.base}/categories').then((r) { if (mounted) setState(() => cats = r['categories'] as List); }).catchError((_) {});
  }

  String fmt(DateTime? v) => v == null ? 'Not set' : '${v.day}/${v.month}/${v.year} ${v.hour.toString().padLeft(2, '0')}:${v.minute.toString().padLeft(2, '0')}';

  Future<void> pick(void Function(DateTime?) set, DateTime? cur) async {
    final date = await showDatePicker(context: context, initialDate: cur ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2035));
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(cur ?? DateTime.now()));
    if (time == null) return;
    set(DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Widget dtRow(String label, DateTime? v, void Function(DateTime?) set) => AppCard(padding: const EdgeInsets.fromLTRB(T.s16, T.s4, T.s8, T.s4), child: ListTile(
    contentPadding: EdgeInsets.zero, dense: true, title: Text(label, style: T.bodyStrong), subtitle: Text(fmt(v), style: T.caption),
    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
      if (v != null) IconButton(tooltip: 'Clear', icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => setState(() => set(null))),
      IconButton(tooltip: 'Pick date and time', icon: const Icon(Icons.event_rounded, color: T.primary), onPressed: () => pick((x) => setState(() => set(x)), v)),
    ])));

  Future<void> save() async {
    final pr = parseRupees(price.text);
    if (title.text.trim().isEmpty) return setState(() => err = 'Enter a product name.');
    if (pr == null || pr <= 0) return setState(() => err = 'Enter a valid price in rupees.');
    final cmp = compare.text.trim().isEmpty ? null : parseRupees(compare.text);
    if (compare.text.trim().isNotEmpty && (cmp == null || cmp <= 0)) return setState(() => err = 'Enter a valid compare-at price.');
    if (cmp != null && cmp < pr) return setState(() => err = 'Compare-at price must be at least the selling price.');
    final cst = cost.text.trim().isEmpty ? null : parseRupees(cost.text);
    if (cost.text.trim().isNotEmpty && (cst == null || cst < 0)) return setState(() => err = 'Enter a valid cost price.');
    final attrMap = <String, String>{};
    for (final pair in attrs) {
      final k = pair[0].text.trim(), v = pair[1].text.trim();
      if (k.isEmpty && v.isEmpty) continue;
      if (k.isEmpty || v.isEmpty) return setState(() => err = 'Each custom detail needs both a label and a value.');
      attrMap[k] = v;
    }
    setState(() { busy = true; err = null; });
    try {
      await c.api.call('PATCH', '${c.base}/products/${d['id']}', {
        'version': d['version'], 'title': title.text.trim(), 'description': desc.text.trim(), 'short_description': short.text.trim(),
        'price_paise': pr, 'compare_at_paise': cmp, 'category_id': categoryId, 'cost_price_paise': cst,
        'compare_at_start': saleStart?.toUtc().toIso8601String(), 'compare_at_end': saleEnd?.toUtc().toIso8601String(),
        'publish_at': pubAt?.toUtc().toIso8601String(), 'unpublish_at': unpubAt?.toUtc().toIso8601String(),
        'brand': brand.text.trim(), 'tags': tags.text.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList(),
        'featured': featured, 'seo_title': seoTitle.text.trim(), 'seo_description': seoDesc.text.trim(),
        'fit': fit.text.trim(), 'fabric': fabric.text.trim(), 'care': care.text.trim(), 'attributes': attrMap, 'status': status,
      });
      if (mounted) Navigator.pop(context);
    } catch (e) { setState(() { busy = false; err = friendly(e); }); }
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Edit product',
    action: FilledButton(onPressed: busy ? null : save, child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.signalInk)) : const Text('Save')),
    children: [
      const SizedBox(height: T.s8),
      const SectionTitle('Basics'),
      TextField(controller: title, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Product name')),
      const SizedBox(height: T.s12),
      TextField(controller: short, maxLength: 300, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Short description', hintText: 'One line shown under the name')),
      const SizedBox(height: T.s12),
      TextField(controller: desc, maxLines: 4, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Full description', alignLabelWithHint: true)),
      const SizedBox(height: T.s12),
      Row(children: [
        Expanded(child: TextField(controller: brand, decoration: const InputDecoration(labelText: 'Brand'))), const SizedBox(width: T.s12),
        Expanded(child: DropdownButtonFormField<String?>(initialValue: categoryId, decoration: const InputDecoration(labelText: 'Category'),
          items: [const DropdownMenuItem(value: null, child: Text('No category')), for (final cat in cats) DropdownMenuItem(value: '${cat['id']}', child: Text('${cat['name']}'))],
          onChanged: (v) => setState(() => categoryId = v))),
      ]),
      const SizedBox(height: T.s12),
      TextField(controller: tags, decoration: const InputDecoration(labelText: 'Tags', hintText: 'cotton, festive, plus size')),
      const SectionTitle('Pricing'),
      Row(children: [
        Expanded(child: TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price', prefixText: '₹ '))), const SizedBox(width: T.s12),
        Expanded(child: TextField(controller: compare, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Compare-at', hintText: 'Was price', prefixText: '₹ '))),
      ]),
      const SizedBox(height: T.s12),
      TextField(controller: cost, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Cost price (private)', hintText: 'Only you see this', prefixText: '₹ ')),
      const SizedBox(height: T.s8),
      dtRow('Sale starts', saleStart, (x) => saleStart = x),
      const SizedBox(height: T.s8),
      dtRow('Sale ends', saleEnd, (x) => saleEnd = x),
      const Padding(padding: EdgeInsets.only(top: T.s4), child: Text('Outside these dates the compare-at price is hidden and no discount badge shows.', style: T.caption)),
      const SectionTitle('Fashion details'),
      Row(children: [
        Expanded(child: TextField(controller: fit, decoration: const InputDecoration(labelText: 'Fit', hintText: 'Slim'))), const SizedBox(width: T.s12),
        Expanded(child: TextField(controller: fabric, decoration: const InputDecoration(labelText: 'Fabric', hintText: 'Handloom cotton'))),
      ]),
      const SizedBox(height: T.s12),
      TextField(controller: care, decoration: const InputDecoration(labelText: 'Care', hintText: 'Cold hand wash')),
      const SizedBox(height: T.s12),
      for (var i = 0; i < attrs.length; i++) Padding(padding: const EdgeInsets.only(bottom: T.s8), child: Row(children: [
        Expanded(child: TextField(controller: attrs[i][0], decoration: const InputDecoration(labelText: 'Label', hintText: 'Occasion'))), const SizedBox(width: T.s12),
        Expanded(child: TextField(controller: attrs[i][1], decoration: const InputDecoration(labelText: 'Value', hintText: 'Festive'))),
        IconButton(tooltip: 'Remove', icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => setState(() => attrs.removeAt(i))),
      ])),
      Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => setState(() => attrs.add([TextEditingController(), TextEditingController()])), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Add custom detail'))),
      const SectionTitle('Merchandising'),
      AppCard(padding: const EdgeInsets.fromLTRB(T.s16, T.s4, T.s8, T.s4), child: SwitchListTile(contentPadding: EdgeInsets.zero, value: featured, onChanged: (v) => setState(() => featured = v),
        title: const Text('Featured product', style: T.bodyStrong), subtitle: const Text('Shows first on your shop page.', style: T.caption))),
      const SizedBox(height: T.s8),
      dtRow('Publish at', pubAt, (x) => pubAt = x),
      const SizedBox(height: T.s8),
      dtRow('Unpublish at', unpubAt, (x) => unpubAt = x),
      const Padding(padding: EdgeInsets.only(top: T.s4), child: Text('Schedule when this product appears in your store. Blank means it follows the status below.', style: T.caption)),
      const SectionTitle('Search listing (SEO)'),
      TextField(controller: seoTitle, maxLength: 70, decoration: const InputDecoration(labelText: 'Search title', hintText: 'Blank = product name + store')),
      const SizedBox(height: T.s12),
      TextField(controller: seoDesc, maxLength: 160, maxLines: 2, decoration: const InputDecoration(labelText: 'Search description', alignLabelWithHint: true)),
      const SectionTitle('Status'),
      SegmentedButton<String>(segments: const [
        ButtonSegment(value: 'draft', label: Text('Draft'), icon: Icon(Icons.edit_outlined)),
        ButtonSegment(value: 'active', label: Text('Active'), icon: Icon(Icons.check_rounded)),
        ButtonSegment(value: 'archived', label: Text('Archived'), icon: Icon(Icons.archive_outlined)),
      ], selected: {status}, onSelectionChanged: (v) => setState(() => status = v.first)),
      if (err != null) Padding(padding: const EdgeInsets.only(top: T.s16), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.error_outline_rounded, size: 18, color: T.error), const SizedBox(width: 8), Expanded(child: Text(err!, style: T.bodySmall.copyWith(color: T.error)))])),
    ],
  );
}

// Related products ("You may also like") chips shown on the product page.
class RelatedChips extends StatelessWidget {
  const RelatedChips(this.ctx, this.id, {super.key, this.refresh});
  final Ctx ctx;
  final String id;
  final Object? refresh;
  @override
  Widget build(BuildContext context) => FutureBuilder(future: ctx.api.call('GET', '${ctx.base}/products/$id/related'), builder: (c, s) {
    if (!s.hasData) return const AppCard(child: SizedBox(height: 40, child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: T.primary)))));
    final rel = ((s.data as Map)['related'] as List);
    if (rel.isEmpty) return const AppCard(child: Text('No related products yet. Add a few and customers see them under this product.', style: T.bodySmall));
    return AppCard(child: Wrap(spacing: 8, runSpacing: 8, children: [
      for (final r in rel) Chip(avatar: r['image_url'] != null ? null : null, label: Text('${r['title']}'), labelStyle: T.bodySmall),
    ]));
  });
}

class RelatedScreen extends StatefulWidget {
  const RelatedScreen(this.ctx, this.id, {super.key});
  final Ctx ctx;
  final String id;
  @override
  State<RelatedScreen> createState() => _RelatedState();
}

class _RelatedState extends State<RelatedScreen> {
  List all = [];
  final chosen = <String>[];
  bool loading = true, busy = false;
  String? err;
  Ctx get c => widget.ctx;

  @override
  void initState() {
    super.initState();
    Future.wait([c.api.call('GET', '${c.base}/products?sort=name'), c.api.call('GET', '${c.base}/products/${widget.id}/related')]).then((rs) {
      if (!mounted) return;
      setState(() {
        all = (rs[0]['products'] as List).where((p) => '${p['id']}' != widget.id).toList();
        chosen.addAll((rs[1]['related'] as List).map((r) => '${r['id']}'));
        loading = false;
      });
    }).catchError((e) { if (mounted) setState(() { err = friendly(e); loading = false; }); });
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      await c.api.call('PUT', '${c.base}/products/${widget.id}/related', {'related_ids': chosen});
      if (mounted) Navigator.pop(context, true);
    } catch (e) { setState(() { busy = false; err = friendly(e); }); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('You may also like'), actions: [TextButton(onPressed: busy ? null : save, child: const Text('Save'))]),
    body: loading ? const ListSkeleton() : err != null ? ErrorState(err!, onRetry: () {}) : ListView(padding: const EdgeInsets.all(T.inset), children: [
      Text('Pick up to 12 products customers see under this one. Order matters; drag is not supported, they show in the order you tap.', style: T.bodySmall),
      const SizedBox(height: T.s12),
      for (final p in all) ...() {
        final pid = '${p['id']}';
        final on = chosen.contains(pid);
        return [AppCard(padding: const EdgeInsets.symmetric(horizontal: T.s12, vertical: T.s4), onTap: () => setState(() {
          if (on) chosen.remove(pid);
          else { if (chosen.length >= 12) { toast(context, 'Up to 12 related products.'); return; } chosen.add(pid); }
        }), child: Row(children: [
          PhotoThumb(p['image_url'] as String?, size: 44),
          const SizedBox(width: T.s12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${p['title']}', style: T.body, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(rupees(int.parse('${p['price_paise']}')), style: T.caption),
          ])),
          if (on) Padding(padding: const EdgeInsets.only(right: 4), child: CircleAvatar(radius: 12, backgroundColor: T.primary, child: Text('${chosen.indexOf(pid) + 1}', style: const TextStyle(color: Colors.white, fontSize: 12))))
          else const Icon(Icons.circle_outlined, color: T.muted, size: 20),
        ])), const SizedBox(height: T.s8)];
      }(),
    ]),
  );
}

/// 5.5 / acceptance 12: paste a product CSV, preview the validation, then import all-or-nothing.
class ImportCsvScreen extends StatefulWidget {
  const ImportCsvScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<ImportCsvScreen> createState() => _ImportCsvState();
}

class _ImportCsvState extends State<ImportCsvScreen> {
  final csv = TextEditingController();
  Map<String, dynamic>? preview;
  bool busy = false;
  String? err;

  Future<void> run(String mode) async {
    if (csv.text.trim().isEmpty) return setState(() => err = 'Paste your CSV first.');
    setState(() { busy = true; err = null; });
    try {
      final j = Map<String, dynamic>.from(await widget.ctx.api.call('POST', '${widget.ctx.base}/products/import', {'csv': csv.text, 'mode': mode}) as Map);
      if (!mounted) return;
      if (mode == 'preview') setState(() { preview = j; busy = false; });
      else { toast(context, 'Imported ${j['products']} products (${j['variants']} variants)'); Navigator.pop(context, true); }
    } catch (e) {
      if (mounted) setState(() { busy = false; err = friendly(e); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final errors = (preview?['errors'] as List?) ?? const [];
    final ok = preview != null && preview!['ok'] == true;
    return FormPage(title: 'Import products (CSV)', action: const SizedBox.shrink(), children: [
        const SizedBox(height: T.s8),
        const AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('One row per size/colour. Rows with the same title become variants of one product.', style: T.bodySmall),
          SizedBox(height: T.s8),
          Text('Columns: title, price, compare_at, category, description, size, colour, stock, sku, status', style: T.caption),
          SizedBox(height: T.s4),
          Text('Prices are in rupees. The category must already exist. Only the title, price and header row are required.', style: T.caption),
        ])),
        const SizedBox(height: T.s16),
        TextField(controller: csv, maxLines: 8, decoration: const InputDecoration(hintText: 'title,price,compare_at,category,description,size,colour,stock,sku,status\n"Handloom Kurta",1299,1699,Kurtas,"Soft cotton",M,Black,5,HK-M-BLK,active', alignLabelWithHint: true)),
        const SizedBox(height: T.s16),
        FilledButton.tonal(onPressed: busy ? null : () => run('preview'), child: Text(busy && preview == null ? 'Checking...' : 'Check file')),
        if (err != null) Padding(padding: const EdgeInsets.only(top: T.s16), child: Text(err!, style: T.bodySmall.copyWith(color: T.error))),
        if (preview != null) ...[
          const SizedBox(height: T.s16),
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ok ? 'Looks good: ${preview!['products']} products from ${preview!['rows']} rows.' : '${errors.length} problem${errors.length == 1 ? '' : 's'} found - nothing was imported.', style: T.bodyStrong),
            for (final e in errors.take(12)) Padding(padding: const EdgeInsets.only(top: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.error_outline_rounded, size: 16, color: T.error), const SizedBox(width: 6),
              Expanded(child: Text('Row ${e['row']} (${e['field']}): ${e['message']}', style: T.bodySmall))])),
            if (errors.length > 12) Padding(padding: const EdgeInsets.only(top: 6), child: Text('...and ${errors.length - 12} more', style: T.caption)),
          ])),
          if (ok) ...[
            const SizedBox(height: T.s16),
            FilledButton(onPressed: busy ? null : () => run('apply'), child: Text(busy ? 'Importing...' : 'Import now')),
            const SizedBox(height: T.s8),
            const Text('The import is all-or-nothing: if anything fails, nothing is added.', style: T.caption),
          ],
        ],
      ]);
  }
}

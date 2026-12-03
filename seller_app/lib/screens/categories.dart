import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<CategoriesScreen> createState() => _CatsState();
}

class _CatsState extends State<CategoriesScreen> {
  List<Map>? rows; String? err;
  Ctx get c => widget.ctx;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final j = await c.api.call('GET', '${c.base}/categories'); if (mounted) setState(() { rows = (j['categories'] as List).cast<Map>(); err = null; }); }
    catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> add({String? parentId}) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (cx) => AlertDialog(
      title: Text(parentId == null ? 'New category' : 'New subcategory'),
      content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Kurtas')),
      actions: [TextButton(onPressed: () => Navigator.pop(cx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(cx, true), child: const Text('Add'))]));
    if (ok != true || ctrl.text.trim().isEmpty) return;
    final r = await guard(context, () => c.api.call('POST', '${c.base}/categories', {'name': ctrl.text.trim(), if (parentId != null) 'parent_id': parentId}));
    if (r != null) { toast(context, 'Category added'); load(); }
  }

  Future<void> rename(Map cat) async {
    final ctrl = TextEditingController(text: '${cat['name']}');
    final ok = await showDialog<bool>(context: context, builder: (cx) => AlertDialog(
      title: const Text('Rename category'),
      content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: 'Name')),
      actions: [TextButton(onPressed: () => Navigator.pop(cx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(cx, true), child: const Text('Save'))]));
    if (ok != true || ctrl.text.trim().isEmpty) return;
    final r = await guard(context, () => c.api.call('PATCH', '${c.base}/categories/${cat['id']}', {'name': ctrl.text.trim()}));
    if (r != null) load();
  }

  Future<void> move(int i, int dir) async {
    final ids = rows!.map((x) => '${x['id']}').toList();
    final j = i + dir;
    if (j < 0 || j >= ids.length) return;
    final t = ids[i]; ids[i] = ids[j]; ids[j] = t;
    setState(() { final m = {for (final x in rows!) '${x['id']}': x}; rows = [for (final id in ids) m[id]!]; });
    await guard(context, () => c.api.call('PUT', '${c.base}/categories/order', {'ids': ids}));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Categories'), actions: [IconButton(onPressed: () => add(), icon: const Icon(Icons.add), tooltip: 'New category')]),
    body: rows == null
        ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
        : ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
            if (rows!.isEmpty) EmptyState(icon: Icons.category_outlined, title: 'No categories yet', body: 'Categories group products on your storefront. You can nest one level, like Kurtas under Clothing.')
            else AppCard(padding: EdgeInsets.zero, child: Column(children: [
              for (var i = 0; i < rows!.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                () { final cat = rows![i]; final isChild = cat['parent_id'] != null;
                  return ListTile(
                    contentPadding: EdgeInsets.only(left: isChild ? 40 : T.s16, right: 4),
                    title: Text('${cat['name']}', style: T.bodyStrong),
                    subtitle: Text('/${cat['slug']}', style: T.caption),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(icon: const Icon(Icons.north_rounded, size: 18), onPressed: i == 0 ? null : () => move(i, -1), tooltip: 'Move up'),
                      PopupMenuButton<String>(color: T.surface, onSelected: (v) async {
                        if (v == 'rename') rename(cat);
                        if (v == 'sub') add(parentId: '${cat['id']}');
                        if (v == 'delete') {
                          final ok = await confirmSheet(context, title: 'Delete this category?', body: 'Only empty categories with no subcategories can be deleted.', confirm: 'Delete', destructive: true);
                          if (ok) { final r = await guard(context, () => c.api.call('DELETE', '${c.base}/categories/${cat['id']}')); if (r != null) load(); }
                        }
                      }, itemBuilder: (_) => [
                        const PopupMenuItem(value: 'rename', child: Text('Rename')),
                        if (!isChild) const PopupMenuItem(value: 'sub', child: Text('Add subcategory')),
                        const PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ]),
                    ]),
                  ); }(),
              ],
            ])),
            const SizedBox(height: T.s12),
            const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 18, color: T.info), SizedBox(width: 8),
              Expanded(child: Text('Categories nest one level deep. Only categories that hold products show on the storefront.', style: T.caption))]),
          ]));
}

class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<CollectionsScreen> createState() => _ColsState();
}

class _ColsState extends State<CollectionsScreen> {
  List<Map>? rows; String? err;
  Ctx get c => widget.ctx;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final j = await c.api.call('GET', '${c.base}/collections'); if (mounted) setState(() { rows = (j['collections'] as List).cast<Map>(); err = null; }); }
    catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> add() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (cx) => AlertDialog(
      title: const Text('New collection'),
      content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: 'Title', hintText: 'e.g. Festive Edit')),
      actions: [TextButton(onPressed: () => Navigator.pop(cx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(cx, true), child: const Text('Create'))]));
    if (ok != true || ctrl.text.trim().isEmpty) return;
    final r = await guard(context, () => c.api.call('POST', '${c.base}/collections', {'title': ctrl.text.trim()}));
    if (r != null) { toast(context, 'Collection created'); load(); }
  }

  String _window(Map c) {
    if (c['starts_at'] == null && c['ends_at'] == null) return 'Always visible';
    final s = c['starts_at'] != null ? 'from ${'${c['starts_at']}'.substring(0, 10)}' : '';
    final e = c['ends_at'] != null ? 'until ${'${c['ends_at']}'.substring(0, 10)}' : '';
    return '$s $e'.trim();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Collections'), actions: [IconButton(onPressed: add, icon: const Icon(Icons.add), tooltip: 'New collection')]),
    body: rows == null
        ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
        : ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
            if (rows!.isEmpty) const EmptyState(icon: Icons.collections_bookmark_outlined, title: 'No collections', body: 'Curate sets like New Arrivals, Festive Edit or Under ₹999 and feature them on your storefront.')
            else AppCard(padding: EdgeInsets.zero, child: Column(children: [
              for (var i = 0; i < rows!.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  title: Text('${rows![i]['title']}', style: T.bodyStrong),
                  subtitle: Text('${rows![i]['active_products']} active products · ${_window(rows![i])}', style: T.caption),
                  leading: Pill(rows![i]['published'] ? 'Live' : 'Draft', tone: rows![i]['published'] ? Tone.success : Tone.neutral),
                  trailing: const Icon(Icons.chevron_right_rounded, color: T.muted),
                  onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => CollectionScreen(c, '${rows![i]['id']}'))); load(); },
                ),
              ],
            ])),
            const SizedBox(height: T.s12),
            const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 18, color: T.info), SizedBox(width: 8),
              Expanded(child: Text('A collection appears on the storefront only when it is published, inside its schedule window and holds at least one active product.', style: T.caption))]),
          ]));
}

class CollectionScreen extends StatefulWidget {
  const CollectionScreen(this.ctx, this.id, {super.key});
  final Ctx ctx; final String id;
  @override
  State<CollectionScreen> createState() => _ColState();
}

class _ColState extends State<CollectionScreen> {
  Map? col; List<Map>? products, all; String? err; bool busy = false;
  Ctx get c => widget.ctx;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await c.api.call('GET', '${c.base}/collections/${widget.id}');
      final pl = await c.api.call('GET', '${c.base}/products');
      if (mounted) setState(() { col = j['collection']; products = (j['products'] as List).cast<Map>(); all = (pl['products'] as List).cast<Map>(); err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Future<void> save({List<String>? ids}) async {
    setState(() => busy = true);
    final r = await guard(context, () => c.api.call('PUT', '${c.base}/collections/${widget.id}/products', {'product_ids': ids ?? products!.map((x) => '${x['id']}').toList()}));
    if (!mounted) return; setState(() => busy = false);
    if (r != null) load();
  }

  Future<void> pick() async {
    final chosen = products!.map((x) => '${x['id']}').toSet();
    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (cx) => StatefulBuilder(builder: (cx, ss) => SafeArea(child: SizedBox(height: 480, child: Column(children: [
      const Padding(padding: EdgeInsets.all(T.s16), child: Text('Choose products', style: T.section)),
      Expanded(child: ListView(children: [
        for (final p in all!) CheckboxListTile(
          value: chosen.contains('${p['id']}'),
          onChanged: (v) => ss(() => v == true ? chosen.add('${p['id']}') : chosen.remove('${p['id']}')),
          title: Text('${p['title']}', style: T.bodySmall),
          secondary: p['status'] == 'active' ? const Pill('Active', tone: Tone.success) : const Pill('Draft', tone: Tone.neutral),
        ),
      ])),
      Padding(padding: const EdgeInsets.all(T.s16), child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
        final keep = products!.map((x) => '${x['id']}').where(chosen.contains).toList();
        final added = chosen.where((id) => !keep.contains(id)).toList();
        Navigator.pop(cx); save(ids: [...keep, ...added]);
      }, child: const Text('Done')))),
    ])))));
  }

  Future<void> move(int i, int dir) async {
    final j = i + dir;
    if (j < 0 || j >= products!.length) return;
    setState(() { final t = products![i]; products![i] = products![j]; products![j] = t; });
    save();
  }

  Future<void> editWindow() async {
    final starts = TextEditingController(text: col!['starts_at']?.toString().substring(0, 10) ?? '');
    final ends = TextEditingController(text: col!['ends_at']?.toString().substring(0, 10) ?? '');
    final ok = await showDialog<bool>(context: context, builder: (cx) => AlertDialog(
      title: const Text('Schedule visibility'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: starts, decoration: const InputDecoration(labelText: 'Show from (YYYY-MM-DD, optional)')), const SizedBox(height: 12),
        TextField(controller: ends, decoration: const InputDecoration(labelText: 'Hide after (YYYY-MM-DD, optional)')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(cx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(cx, true), child: const Text('Save'))]));
    if (ok != true) return;
    DateTime? d(String s) => s.trim().isEmpty ? null : DateTime.tryParse(s.trim());
    final st = d(starts.text), en = d(ends.text);
    final r = await guard(context, () => c.api.call('PATCH', '${c.base}/collections/${widget.id}', {
      'starts_at': st?.toUtc().toIso8601String(), 'ends_at': en != null ? en.add(const Duration(days: 1)).toUtc().toIso8601String() : null }));
    if (r != null) { toast(context, 'Schedule saved'); load(); }
  }

  @override
  Widget build(BuildContext context) {
    if (col == null) return Scaffold(appBar: AppBar(title: const Text('Collection')), body: err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton());
    return Scaffold(
      appBar: AppBar(title: Text('${col!['title']}'), actions: [
        IconButton(tooltip: 'Share collection link', onPressed: () async {
          final j = await guard(context, () => c.api.call('GET', '${c.base}/collections/${widget.id}'));
          if (j == null || !mounted) return;
          final origin = c.publicUrl.split('/s/').first;
          final url = '$origin${j['share_url']}';
          showModalBottomSheet(context: context, showDragHandle: true, builder: (x) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(leading: const Icon(Icons.copy_rounded), title: const Text('Copy link'), onTap: () async {
              Navigator.pop(x); await Clipboard.setData(ClipboardData(text: url));
              if (mounted) toast(context, 'Collection link copied');
            }),
            ListTile(leading: const Icon(Icons.share_rounded), title: const Text('Share'), onTap: () { Navigator.pop(x); Share.share('${col!['title']} at ${c.store['name']}: $url'); }),
            ListTile(leading: const Icon(Icons.qr_code_rounded), title: const Text('QR code'), onTap: () {
              Navigator.pop(x);
              showDialog(context: context, builder: (y) => AlertDialog(title: const Text('Collection QR code'),
                content: SizedBox(width: 240, height: 240, child: Center(child: QrImageView(data: url, size: 220))),
                actions: [TextButton(onPressed: () => Navigator.pop(y), child: const Text('Close'))]));
            }),
            const SizedBox(height: T.s8),
          ])));
        }, icon: const Icon(Icons.share_outlined)),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          SwitchListTile(value: col!['published'] == true, onChanged: (v) async {
            final r = await guard(context, () => c.api.call('PATCH', '${c.base}/collections/${widget.id}', {'published': v}));
            if (r != null) load();
          }, title: const Text('Published', style: T.bodyStrong), subtitle: const Text('Visible on the storefront during its schedule window.', style: T.caption)),
          const Divider(height: 1),
          ListTile(title: const Text('Schedule', style: T.bodyStrong),
            subtitle: Text('${col!['starts_at'] ?? 'no start'} → ${col!['ends_at'] ?? 'no end'}', style: T.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.edit_outlined, color: T.muted), onTap: editWindow),
        ])),
        const SectionTitle('Products (in this order)'),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          if (products!.isEmpty) const Padding(padding: EdgeInsets.all(T.s16), child: Text('No products yet.', style: T.bodySmall))
          else for (var i = 0; i < products!.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              title: Text('${products![i]['title']}', style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('₹${int.parse('${products![i]['price_paise']}') ~/ 100} · ${products![i]['available']} in stock', style: T.caption),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(icon: const Icon(Icons.north_rounded, size: 18), onPressed: i == 0 || busy ? null : () => move(i, -1)),
                IconButton(icon: const Icon(Icons.close_rounded, size: 18, color: T.error), onPressed: busy ? null : () { setState(() => products!.removeAt(i)); save(); }),
              ]),
            ),
          ],
          const Divider(height: 1),
          Padding(padding: const EdgeInsets.all(T.s12), child: SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: pick, icon: const Icon(Icons.add, size: 18), label: const Text('Add products')))),
        ])),
      ]));
  }
}

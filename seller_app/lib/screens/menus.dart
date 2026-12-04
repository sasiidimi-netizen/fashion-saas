import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

/// Navigation menus: the header/drawer and footer link lists. A menu left empty
/// keeps the store's built-in links. Links start with / (a store path like
/// /shop or /pages/our-story) or https://.
class MenusScreen extends StatefulWidget {
  const MenusScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<MenusScreen> createState() => _MenusState();
}

class _MenusState extends State<MenusScreen> {
  Map<String, List<Map<String, String>>>? menus;
  List<Map<String, dynamic>> pages = [];
  String? loadErr;
  bool dirty = false, busy = false;
  static const _which = ['header', 'footer'];
  static const _titles = {'header': 'Header menu', 'footer': 'Footer menu'};
  static const _hints = {
    'header': 'Shown in the menu button and along the top on wide screens.',
    'footer': 'Shown as the quick links at the bottom of every page.',
  };

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final j = Map<String, dynamic>.from(await widget.ctx.api.call('GET', '${widget.ctx.base}/menus') as Map);
      menus = {for (final w in _which) w: [for (final it in (j[w] as List? ?? [])) {'label': '${(it as Map)['label']}', 'url': '${it['url']}'}]};
      try {
        final pj = Map<String, dynamic>.from(await widget.ctx.api.call('GET', '${widget.ctx.base}/pages') as Map);
        pages = [for (final p in (pj['pages'] as List)) Map<String, dynamic>.from(p as Map)];
      } catch (_) {}
      if (mounted) setState(() {});
    } catch (e) { if (mounted) setState(() => loadErr = friendly(e)); }
  }

  void _move(String w, int i, int dir) => setState(() { final x = menus![w]!.removeAt(i); menus![w]!.insert(i + dir, x); dirty = true; });

  Future<void> _editLink(String w, [int? i]) async {
    final label = TextEditingController(text: i == null ? '' : menus![w]![i]['label']);
    final url = TextEditingController(text: i == null ? '' : menus![w]![i]['url']);
    final saved = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (bc) => Padding(
        padding: EdgeInsets.only(left: T.s16, right: T.s16, bottom: MediaQuery.of(bc).viewInsets.bottom + T.s16),
        child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(i == null ? 'Add link' : 'Edit link', style: T.title), const SizedBox(height: T.s12),
          Padding(padding: const EdgeInsets.only(bottom: T.s12), child: TextField(controller: label, maxLength: 40, decoration: const InputDecoration(labelText: 'Label', counterText: ''))),
          Padding(padding: const EdgeInsets.only(bottom: T.s8), child: TextField(controller: url, decoration: const InputDecoration(labelText: 'Link', helperText: '/shop, /collections, /pages/... or https://'))),
          if (pages.isNotEmpty) Align(alignment: Alignment.centerLeft, child: Wrap(spacing: T.s8, children: [
            for (final p in pages) ActionChip(label: Text('${p['title']}'), onPressed: () { url.text = '/pages/${p['handle']}'; }),
          ])),
          const SizedBox(height: T.s12),
          FilledButton(onPressed: () {
            if (label.text.trim().isEmpty) return toast(bc, 'Give the link a label.');
            final u = url.text.trim();
            if (!RegExp(r'^(/|https://)').hasMatch(u)) return toast(bc, 'The link must start with / or https://');
            Navigator.pop(bc, true);
          }, child: const Text('Done')),
        ]))),
    );
    if (saved != true || !mounted) return;
    setState(() {
      final item = {'label': label.text.trim(), 'url': url.text.trim()};
      if (i == null) menus![w]!.add(item); else menus![w]![i] = item;
      dirty = true;
    });
  }

  Future<void> save() async {
    setState(() => busy = true);
    final r = await guard(context, () => widget.ctx.api.call('PUT', '${widget.ctx.base}/menus', {'header': menus!['header'], 'footer': menus!['footer']}));
    if (!mounted) return;
    setState(() { busy = false; if (r != null) dirty = false; });
    if (r != null) { toast(context, 'Menus updated'); Navigator.pop(context); }
  }

  Widget _menu(String w) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle(_titles[w]!),
        Text(_hints[w]!, style: T.caption),
        if (menus![w]!.isEmpty) const Padding(padding: EdgeInsets.only(top: 4), child: Text('No custom links: the built-in links are used.', style: T.caption)),
        const SizedBox(height: T.s8),
        if (menus![w]!.isNotEmpty) AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (var i = 0; i < menus![w]!.length; i++) Container(
            decoration: BoxDecoration(border: i < menus![w]!.length - 1 ? const Border(bottom: BorderSide(color: T.border)) : null),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: T.s12, vertical: 4), child: Row(children: [
              Column(children: [
                IconButton(tooltip: 'Move up', visualDensity: VisualDensity.compact, onPressed: i == 0 ? null : () => _move(w, i, -1), icon: const Icon(Icons.arrow_upward_rounded, size: 18)),
                IconButton(tooltip: 'Move down', visualDensity: VisualDensity.compact, onPressed: i == menus![w]!.length - 1 ? null : () => _move(w, i, 1), icon: const Icon(Icons.arrow_downward_rounded, size: 18)),
              ]),
              const SizedBox(width: 4),
              Expanded(child: InkWell(onTap: () => _editLink(w, i), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(menus![w]![i]['label']!, style: T.bodyStrong),
                Text(menus![w]![i]['url']!, style: T.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]))),
              IconButton(tooltip: 'Remove', visualDensity: VisualDensity.compact, onPressed: () => setState(() { menus![w]!.removeAt(i); dirty = true; }), icon: const Icon(Icons.delete_outline_rounded, size: 20)),
            ]))),
        ])),
        Padding(padding: const EdgeInsets.symmetric(vertical: T.s8), child: OutlinedButton.icon(
          onPressed: menus![w]!.length >= 20 ? null : () => _editLink(w), icon: const Icon(Icons.add_rounded), label: const Text('Add link'))),
      ]);

  @override
  Widget build(BuildContext context) {
    if (menus == null) {
      return Scaffold(appBar: AppBar(title: const Text('Menus')), body: loadErr != null ? ErrorState(loadErr!, onRetry: () { setState(() => loadErr = null); load(); }) : const ListSkeleton());
    }
    return FormPage(
      title: 'Menus',
      action: FilledButton(onPressed: busy || !dirty ? null : save, child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.signalInk)) : const Text('Save')),
      children: [_menu('header'), _menu('footer')],
    );
  }
}

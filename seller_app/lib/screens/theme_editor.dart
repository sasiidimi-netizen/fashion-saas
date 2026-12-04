import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

/// Homepage sections editor: an ordered list of typed, individually configurable
/// sections, saved to the storefront's sections engine. Mirrors the section model
/// of modern store themes (banner, featured products, rich text, image with text).
class HomeSectionsScreen extends StatefulWidget {
  const HomeSectionsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<HomeSectionsScreen> createState() => _HomeSectionsState();
}

class _HomeSectionsState extends State<HomeSectionsScreen> {
  List<Map<String, dynamic>>? sections;
  Map<String, Map<String, String>> typeInfo = {};
  String? loadErr;
  bool dirty = false, busy = false;
  // One instance per store makes sense for these; free-text blocks can repeat.
  static const _single = {'hero_banner', 'categories', 'featured_products', 'about'};

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final j = Map<String, dynamic>.from(await widget.ctx.api.call('GET', '${widget.ctx.base}/sections') as Map);
      typeInfo = {for (final t in (j['types'] as List)) '${(t as Map)['type']}': {'name': '${t['name']}', 'blurb': '${t['blurb']}'}};
      sections = [for (final s in (j['sections'] as List)) Map<String, dynamic>.from(s as Map)];
      if (mounted) setState(() {});
    } catch (e) { if (mounted) setState(() => loadErr = friendly(e)); }
  }

  String _name(String type) => typeInfo[type]?['name'] ?? type;
  String _blurb(String type) => typeInfo[type]?['blurb'] ?? '';

  String _summary(Map<String, dynamic> s) {
    final st = Map<String, dynamic>.from(s['settings'] as Map? ?? {});
    String str(String k) => '${st[k] ?? ''}'.trim();
    switch (s['type']) {
      case 'hero_banner': return str('heading').isNotEmpty ? str('heading') : 'Store name over your cover photo';
      case 'categories': return str('heading').isNotEmpty ? str('heading') : _blurb('categories');
      case 'featured_products': return '${str('heading').isNotEmpty ? str('heading') : 'New arrivals'} · up to ${st['count'] ?? 8} products';
      case 'about': return str('heading').isNotEmpty ? str('heading') : _blurb('about');
      case 'rich_text': return str('text').isNotEmpty ? (str('text').length > 48 ? '${str('text').substring(0, 48)}...' : str('text')) : _blurb('rich_text');
      case 'image_with_text': return str('heading').isNotEmpty ? str('heading') : _blurb('image_with_text');
    }
    return '';
  }

  void _move(int i, int dir) => setState(() { final x = sections!.removeAt(i); sections!.insert(i + dir, x); dirty = true; });

  Future<void> _remove(int i) async {
    final ok = await confirmSheet(context, title: 'Remove this section?', body: 'It stops showing on your home page. You can add it again later.', confirm: 'Remove', destructive: true);
    if (ok) setState(() { sections!.removeAt(i); dirty = true; });
  }

  void _add() {
    final present = sections!.map((s) => '${s['type']}').toSet();
    showModalBottomSheet(context: context, showDragHandle: true, builder: (c) => SafeArea(child: ListView(shrinkWrap: true, children: [
      const Padding(padding: EdgeInsets.fromLTRB(T.s16, 0, T.s16, T.s8), child: Text('Add a section', style: T.title)),
      for (final e in typeInfo.entries)
        ListTile(
          enabled: !_single.contains(e.key) || !present.contains(e.key),
          title: Text(e.value['name']!),
          subtitle: Text(_single.contains(e.key) && present.contains(e.key) ? 'Already on your home page' : e.value['blurb']!),
          onTap: () {
            Navigator.pop(c);
            setState(() {
              sections!.add({'id': '', 'type': e.key, 'enabled': true, 'settings': _defaults(e.key)});
              dirty = true;
            });
            _edit(sections!.length - 1);
          },
        ),
    ])));
  }

  Map<String, dynamic> _defaults(String type) {
    switch (type) {
      case 'hero_banner': return {'heading': '', 'subtext': '', 'image_url': null, 'button_label': 'Shop now', 'button_link': '/shop'};
      case 'categories': return <String, dynamic>{};
      case 'featured_products': return {'heading': 'New arrivals', 'count': 8};
      case 'about': return {'show_read_more': true};
      case 'rich_text': return {'heading': '', 'text': ''};
      case 'image_with_text': return {'image_url': null, 'heading': '', 'text': '', 'button_label': '', 'button_link': '/shop', 'layout': 'left'};
    }
    return <String, dynamic>{};
  }

  Future<void> _edit(int i) async {
    final s = sections![i];
    final type = '${s['type']}';
    final st = Map<String, dynamic>.from(s['settings'] as Map? ?? {});
    final c = <String, TextEditingController>{
      for (final k in ['heading', 'subtext', 'text', 'button_label', 'button_link', 'image_url']) k: TextEditingController(text: st[k] == null ? '' : '${st[k]}'),
    };
    final count = TextEditingController(text: '${st['count'] ?? 8}');
    var showMore = st['show_read_more'] != false;
    var layout = '${st['layout'] ?? 'left'}';

    Widget f(String k, String label, {int lines = 1, String? helper, TextInputType? type, int? max}) => Padding(
        padding: const EdgeInsets.only(bottom: T.s12),
        child: TextField(controller: c[k], minLines: lines, maxLines: lines == 1 ? 1 : lines + 3, keyboardType: type, maxLength: max,
            decoration: InputDecoration(labelText: label, helperText: helper, counterText: '')));

    final saved = await showModalBottomSheet<Map<String, dynamic>>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (bc) => StatefulBuilder(builder: (bc, setS) => Padding(
        padding: EdgeInsets.only(left: T.s16, right: T.s16, bottom: MediaQuery.of(bc).viewInsets.bottom + T.s16),
        child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_name(type), style: T.title), const SizedBox(height: T.s12),
          if (type == 'hero_banner') ...[
            f('heading', 'Heading', max: 80, helper: 'Leave blank for your store name.'),
            f('subtext', 'Subtext', lines: 2, max: 200, helper: 'Leave blank for your tagline.'),
            f('button_label', 'Button label', max: 30),
            f('button_link', 'Button link', helper: 'Starts with / or https://. /shop is your shop page.'),
            const Text('The banner photo is your cover photo, set under Storefront.', style: T.caption),
            const SizedBox(height: T.s8),
          ],
          if (type == 'categories') f('heading', 'Heading (optional)', max: 60),
          if (type == 'featured_products') ...[
            f('heading', 'Heading', max: 60),
            Padding(padding: const EdgeInsets.only(bottom: T.s12), child: TextField(controller: count, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Number of products (2 to 24)'))),
          ],
          if (type == 'about') ...[
            f('heading', 'Heading (optional)', max: 80, helper: 'Leave blank for "About your store".'),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show read-more link'), subtitle: const Text('Links to your About page.', style: T.caption), value: showMore, onChanged: (v) => setS(() => showMore = v)),
          ],
          if (type == 'rich_text') ...[
            f('heading', 'Heading (optional)', max: 80),
            f('text', 'Text', lines: 3, max: 2000),
          ],
          if (type == 'image_with_text') ...[
            f('heading', 'Heading', max: 80),
            f('text', 'Text', lines: 3, max: 2000),
            f('image_url', 'Image web address (optional)', helper: 'Leave blank for a colour block.'),
            f('button_label', 'Button label (optional)', max: 30),
            f('button_link', 'Button link', helper: 'Starts with / or https://.'),
            DropdownButtonFormField<String>(value: layout, decoration: const InputDecoration(labelText: 'Image position'), items: const [
              DropdownMenuItem(value: 'left', child: Text('Image on the left')),
              DropdownMenuItem(value: 'right', child: Text('Image on the right')),
            ], onChanged: (v) => setS(() => layout = v ?? 'left')),
          ],
          const SizedBox(height: T.s12),
          FilledButton(onPressed: () {
            String str(String k) => c[k]!.text.trim();
            String? linkError() {
              final l = str('button_link');
              return l.isNotEmpty && !RegExp(r'^(/|https://)').hasMatch(l) ? 'Button link must start with / or https://' : null;
            }
            final out = <String, dynamic>{};
            switch (type) {
              case 'hero_banner':
                final e = linkError(); if (e != null) return toast(bc, e);
                out.addAll({'heading': str('heading'), 'subtext': str('subtext'), 'image_url': st['image_url'], 'button_label': str('button_label').isEmpty ? 'Shop now' : str('button_label'), 'button_link': str('button_link').isEmpty ? '/shop' : str('button_link')});
              case 'categories':
                if (str('heading').isNotEmpty) out['heading'] = str('heading');
              case 'featured_products':
                final n = int.tryParse(count.text.trim());
                if (n == null || n < 2 || n > 24) return toast(bc, 'Number of products must be between 2 and 24.');
                out.addAll({'heading': str('heading').isEmpty ? 'New arrivals' : str('heading'), 'count': n});
              case 'about':
                if (str('heading').isNotEmpty) out['heading'] = str('heading');
                out['show_read_more'] = showMore;
              case 'rich_text':
                if (str('text').isEmpty) return toast(bc, 'Add some text for this section.');
                out.addAll({'heading': str('heading'), 'text': str('text')});
              case 'image_with_text':
                final e = linkError(); if (e != null) return toast(bc, e);
                final img = str('image_url');
                if (img.isNotEmpty && !RegExp(r'^https://').hasMatch(img)) return toast(bc, 'Image address must start with https://');
                out.addAll({'image_url': img.isEmpty ? null : img, 'heading': str('heading'), 'text': str('text'), 'layout': layout});
                if (str('button_label').isNotEmpty) out['button_label'] = str('button_label');
                out['button_link'] = str('button_link').isEmpty ? '/shop' : str('button_link');
            }
            Navigator.pop(bc, out);
          }, child: const Text('Done')),
        ]))),
      ),
    );
    if (saved != null) setState(() { sections![i] = {...s, 'settings': saved}; dirty = true; });
  }

  Future<void> save() async {
    setState(() => busy = true);
    final r = await guard(context, () => widget.ctx.api.call('PUT', '${widget.ctx.base}/sections', {'sections': sections}));
    if (!mounted) return;
    setState(() => busy = false);
    if (r != null) { toast(context, 'Homepage updated'); Navigator.pop(context); }
  }

  @override
  Widget build(BuildContext context) {
    if (sections == null) {
      return Scaffold(appBar: AppBar(title: const Text('Homepage sections')), body: loadErr != null ? ErrorState(loadErr!, onRetry: () { setState(() => loadErr = null); load(); }) : const ListSkeleton());
    }
    return FormPage(
      title: 'Homepage sections',
      action: FilledButton(onPressed: busy || !dirty ? null : save, child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.signalInk)) : const Text('Save')),
      children: [
        const Text('Arrange what shoppers see on your home page. Turn a section off to hide it without losing its settings.', style: T.caption),
        const SizedBox(height: T.s12),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (var i = 0; i < sections!.length; i++) Container(
            decoration: BoxDecoration(border: i < sections!.length - 1 ? const Border(bottom: BorderSide(color: T.border)) : null),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: T.s12, vertical: 6), child: Row(children: [
              Column(children: [
                IconButton(tooltip: 'Move up', visualDensity: VisualDensity.compact, onPressed: i == 0 ? null : () => _move(i, -1), icon: const Icon(Icons.arrow_upward_rounded, size: 18)),
                IconButton(tooltip: 'Move down', visualDensity: VisualDensity.compact, onPressed: i == sections!.length - 1 ? null : () => _move(i, 1), icon: const Icon(Icons.arrow_downward_rounded, size: 18)),
              ]),
              const SizedBox(width: 4),
              Expanded(child: InkWell(onTap: () => _edit(i), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_name('${sections![i]['type']}'), style: T.bodyStrong),
                Text(_summary(sections![i]), style: T.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
              ]))),
              Switch(value: sections![i]['enabled'] != false, onChanged: (v) => setState(() { sections![i]['enabled'] = v; dirty = true; })),
              IconButton(tooltip: 'Remove', visualDensity: VisualDensity.compact, onPressed: () => _remove(i), icon: const Icon(Icons.delete_outline_rounded, size: 20)),
            ]))),
        ])),
        const SizedBox(height: T.s12),
        OutlinedButton.icon(onPressed: sections!.length >= 20 ? null : _add, icon: const Icon(Icons.add_rounded), label: const Text('Add section')),
      ],
    );
  }
}

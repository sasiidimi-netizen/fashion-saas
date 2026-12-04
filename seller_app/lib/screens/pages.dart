import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

/// Custom pages: seller-authored content pages (e.g. "Our story", "Size and care")
/// published at /s/<store>/pages/<handle> and linked from menus.
class PagesScreen extends StatefulWidget {
  const PagesScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<PagesScreen> createState() => _PagesState();
}

class _PagesState extends State<PagesScreen> {
  List<Map<String, dynamic>>? pages;
  String? loadErr;
  bool busy = false;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final j = Map<String, dynamic>.from(await widget.ctx.api.call('GET', '${widget.ctx.base}/pages') as Map);
      pages = [for (final p in (j['pages'] as List)) Map<String, dynamic>.from(p as Map)];
      if (mounted) setState(() {});
    } catch (e) { if (mounted) setState(() => loadErr = friendly(e)); }
  }

  Future<void> _edit([Map<String, dynamic>? p]) async {
    final isNew = p == null;
    final title = TextEditingController(text: p?['title'] as String? ?? '');
    final body = TextEditingController(text: p?['body'] as String? ?? '');
    var published = p?['published'] != false;
    final saved = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (bc) => StatefulBuilder(builder: (bc, setS) => Padding(
        padding: EdgeInsets.only(left: T.s16, right: T.s16, bottom: MediaQuery.of(bc).viewInsets.bottom + T.s16),
        child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(isNew ? 'New page' : 'Edit page', style: T.title), const SizedBox(height: T.s12),
          Padding(padding: const EdgeInsets.only(bottom: T.s12), child: TextField(controller: title, maxLength: 120, decoration: const InputDecoration(labelText: 'Title', counterText: ''))),
          Padding(padding: const EdgeInsets.only(bottom: T.s12), child: TextField(controller: body, minLines: 5, maxLines: 12, maxLength: 20000,
              decoration: const InputDecoration(labelText: 'Content', alignLabelWithHint: true, counterText: '', helperText: 'A blank line starts a new paragraph.'))),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Visible on the store'), subtitle: const Text('Hidden pages keep their content.', style: T.caption), value: published, onChanged: (v) => setS(() => published = v)),
          const SizedBox(height: T.s12),
          FilledButton(onPressed: () {
            if (title.text.trim().isEmpty) return toast(bc, 'Give the page a title.');
            Navigator.pop(bc, true);
          }, child: Text(isNew ? 'Add page' : 'Done')),
        ]))),
      ),
    );
    if (saved != true || !mounted) return;
    setState(() => busy = true);
    final r = await guard(context, () => isNew
        ? widget.ctx.api.call('POST', '${widget.ctx.base}/pages', {'title': title.text.trim(), 'body': body.text.trim(), 'published': published})
        : widget.ctx.api.call('PATCH', '${widget.ctx.base}/pages/${p['id']}', {'title': title.text.trim(), 'body': body.text.trim(), 'published': published}));
    if (!mounted) return;
    setState(() => busy = false);
    if (r != null) { toast(context, isNew ? 'Page added' : 'Page updated'); load(); }
  }

  Future<void> _remove(Map<String, dynamic> p) async {
    final ok = await confirmSheet(context, title: 'Delete "${p['title']}"?', body: 'The page and its web address stop working. Links to it in menus stay until you remove them.', confirm: 'Delete', destructive: true);
    if (!ok) return;
    final r = await guard(context, () => widget.ctx.api.call('DELETE', '${widget.ctx.base}/pages/${p['id']}'));
    if (r != null && mounted) { toast(context, 'Page deleted'); load(); }
  }

  @override
  Widget build(BuildContext context) {
    if (pages == null) {
      return Scaffold(appBar: AppBar(title: const Text('Pages')), body: loadErr != null ? ErrorState(loadErr!, onRetry: () { setState(() => loadErr = null); load(); }) : const ListSkeleton());
    }
    return FormPage(
      title: 'Pages',
      action: FilledButton.icon(onPressed: busy ? null : () => _edit(), icon: const Icon(Icons.add_rounded), label: const Text('Add page')),
      children: [
        const Text('Your own pages, like "Our story" or "Size and care". Link them from Menus.', style: T.caption),
        const SizedBox(height: T.s12),
        if (pages!.isEmpty)
          const AppCard(child: Padding(padding: EdgeInsets.symmetric(vertical: T.s20), child: Center(child: Text('No pages yet.', style: T.caption))))
        else
          AppCard(padding: EdgeInsets.zero, child: Column(children: [
            for (var i = 0; i < pages!.length; i++) Container(
              decoration: BoxDecoration(border: i < pages!.length - 1 ? const Border(bottom: BorderSide(color: T.border)) : null),
              child: ListTile(
                title: Text('${pages![i]['title']}', style: T.bodyStrong),
                subtitle: Text('/pages/${pages![i]['handle']}${pages![i]['published'] == false ? ' · hidden' : ''}', style: T.caption),
                trailing: IconButton(tooltip: 'Delete', onPressed: busy ? null : () => _remove(pages![i]), icon: const Icon(Icons.delete_outline_rounded, size: 20)),
                onTap: busy ? null : () => _edit(pages![i]),
              )),
          ])),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'package:image_picker/image_picker.dart';
import 'shell.dart';

String _d(dynamic iso) => '$iso'.length >= 10 ? '$iso'.substring(0, 10) : '$iso';

class HelpScreen extends StatefulWidget {
  const HelpScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<HelpScreen> createState() => _HelpState();
}

class _HelpState extends State<HelpScreen> {
  List<Map>? articles, tickets;
  String? err;
  final q = TextEditingController();
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final a = await widget.ctx.api.call('GET', '${widget.ctx.base}/help/articles${q.text.trim().isEmpty ? '' : '?q=${Uri.encodeQueryComponent(q.text.trim())}'}');
      final t = await widget.ctx.api.call('GET', '${widget.ctx.base}/help/tickets');
      if (mounted) setState(() { articles = (a['articles'] as List).cast<Map>(); tickets = (t['tickets'] as List).cast<Map>(); err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Help and support')),
    body: articles == null
        ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
        : RefreshIndicator(color: T.primary, onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
            TextField(controller: q, decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: 'Search help articles', suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: load),), onSubmitted: (_) => load()),
            const SizedBox(height: T.s16),
            if (articles!.isEmpty) const EmptyState(icon: Icons.search_off_rounded, title: 'No articles found', body: 'Try different words, or create a support ticket below.')
            else AppCard(padding: EdgeInsets.zero, child: Column(children: [
              for (var i = 0; i < articles!.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(title: Text('${articles![i]['title']}', style: T.bodyStrong), trailing: const Icon(Icons.chevron_right_rounded, color: T.muted),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ArticleScreen(articles![i])))),
              ],
            ])),
            const SectionTitle('Support tickets'),
            AppCard(padding: EdgeInsets.zero, child: Column(children: [
              if (tickets!.isEmpty)
                const Padding(padding: EdgeInsets.all(T.s16), child: Text('No tickets yet.', style: T.bodySmall))
              else
                for (var i = 0; i < tickets!.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    title: Text('${tickets![i]['subject']}', style: T.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${tickets![i]['category']}${tickets![i]['order_number'] != null ? ' · order #${tickets![i]['order_number']}' : ''} · ${_d(tickets![i]['updated_at'])}', style: T.caption),
                    trailing: Pill('${tickets![i]['status']}'.replaceAll('_', ' '), tone: tickets![i]['status'] == 'open' ? Tone.warning : (tickets![i]['status'] == 'closed' ? Tone.neutral : Tone.info)),
                    onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => TicketScreen(widget.ctx, '${tickets![i]['id']}'))); load(); },
                  ),
                ],
              const Divider(height: 1),
              Padding(padding: const EdgeInsets.all(T.s12), child: Row(children: [
                Expanded(child: OutlinedButton.icon(onPressed: () async { final made = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => NewTicketScreen(widget.ctx))); if (made == true) load(); }, icon: const Icon(Icons.add, size: 18), label: const Text('New ticket'))),
                const SizedBox(width: T.s12),
                Expanded(child: OutlinedButton.icon(onPressed: () async { final made = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ReportProblemScreen(widget.ctx))); if (made == true) load(); }, icon: const Icon(Icons.report_outlined, size: 18), label: const Text('Report a problem'))),
              ])),
            ])),
          ])));
}

class ArticleScreen extends StatelessWidget {
  const ArticleScreen(this.article, {super.key});
  final Map article;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${article['title']}')),
    body: ListView(padding: const EdgeInsets.all(T.inset), children: [AppCard(child: Text('${article['body']}', style: T.body))]));
}

class TicketScreen extends StatefulWidget {
  const TicketScreen(this.ctx, this.id, {super.key});
  final Ctx ctx; final String id;
  @override
  State<TicketScreen> createState() => _TicketState();
}

class _TicketState extends State<TicketScreen> {
  Map? t; List<Map>? msgs; String? err;
  final reply = TextEditingController();
  final List<Map<String, String>> replyAtts = [];
  bool uploading = false;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final j = await widget.ctx.api.call('GET', '${widget.ctx.base}/help/tickets/${widget.id}'); if (mounted) setState(() { t = j['ticket']; msgs = (j['messages'] as List).cast<Map>(); err = null; }); }
    catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t == null ? 'Ticket' : '${t!['subject']}', maxLines: 1, overflow: TextOverflow.ellipsis), actions: [
      if (t != null && t!['status'] != 'closed') TextButton(onPressed: () async {
        final ok = await confirmSheet(context, title: 'Close this ticket?', body: 'You can create a new ticket if the problem comes back.', confirm: 'Close ticket');
        if (ok) { final r = await guard(context, () => widget.ctx.api.call('POST', '${widget.ctx.base}/help/tickets/${widget.id}/close')); if (r != null) load(); }
      }, child: const Text('Close')),
    ]),
    body: t == null
        ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
        : Column(children: [
            Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s8), children: [
              Row(children: [
                Pill('${t!['status']}'.replaceAll('_', ' '), tone: t!['status'] == 'open' ? Tone.warning : Tone.neutral), const SizedBox(width: 8),
                Text('${t!['category']}${t!['order_number'] != null ? ' · order #${t!['order_number']}' : ''}', style: T.caption),
              ]),
              const SizedBox(height: T.s12),
              for (final m in msgs!) Padding(padding: const EdgeInsets.only(bottom: T.s12), child: Align(
                alignment: m['author_kind'] == 'seller' ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(constraints: const BoxConstraints(maxWidth: 300), padding: const EdgeInsets.all(T.s12), decoration: BoxDecoration(
                  color: m['author_kind'] == 'seller' ? T.tint : T.surface, borderRadius: BorderRadius.circular(T.rInput), border: Border.all(color: T.border)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${m['author']} · ${_d(m['created_at'])}', style: T.caption), const SizedBox(height: 4),
                    Text('${m['body']}', style: T.bodySmall),
                    for (final a in (m['attachments'] as List)) Padding(padding: const EdgeInsets.only(top: 4), child: Row(children: [const Icon(Icons.attach_file_rounded, size: 14, color: T.muted), Text(' ${a['name']}', style: T.caption)])),
                  ])))),
            ])),
            if (t!['status'] != 'closed') SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s12), child: Row(children: [
              Expanded(child: TextField(controller: reply, decoration: const InputDecoration(hintText: 'Write a reply'))),
              const SizedBox(width: T.s8),
              IconButton.filled(onPressed: () async {
                if (reply.text.trim().isEmpty) return;
                final r = await guard(context, () => widget.ctx.api.call('POST', '${widget.ctx.base}/help/tickets/${widget.id}/messages', {'body': reply.text.trim(), 'attachments': []}));
                if (r != null) { reply.clear(); load(); }
              }, icon: const Icon(Icons.send_rounded)),
            ]))),
          ]));
}


/// Shared photo-attachment uploader for help tickets (spec 5.19).
Future<Map<String, String>?> pickTicketAttachment(Ctx ctx) async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
  if (f == null) return null;
  final bytes = await f.readAsBytes();
  final r = await ctx.api.upload('${ctx.base}/help-attachment', bytes, 'image/jpeg');
  if (r == null || r['url'] == null) return null;
  return {'url': '${r['url']}', 'name': f.name};
}

/// Renders pending attachment chips with a remove action.
Widget attachmentChips(List<Map<String, String>> atts, void Function(int) remove) => Wrap(spacing: 8, runSpacing: 4, children: [
      for (var i = 0; i < atts.length; i++)
        Chip(avatar: const Icon(Icons.attach_file_rounded, size: 14), label: Text(atts[i]['name'] ?? 'photo', style: T.caption), onDeleted: () => remove(i), visualDensity: VisualDensity.compact),
    ]);

class NewTicketScreen extends StatefulWidget {
  const NewTicketScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<NewTicketScreen> createState() => _NewTicketState();
}

class _NewTicketState extends State<NewTicketScreen> {
  final subject = TextEditingController(), body = TextEditingController();
  String category = 'general'; String? err; bool busy = false, uploading = false;
  final List<Map<String, String>> atts = [];
  @override
  Widget build(BuildContext context) => FormPage(title: 'New ticket',
    action: FilledButton(onPressed: busy ? null : () async {
      if (subject.text.trim().length < 4 || body.text.trim().length < 4) { setState(() => err = 'Add a subject and a short description.'); return; }
      setState(() { busy = true; err = null; });
      final r = await guard(context, () => widget.ctx.api.call('POST', '${widget.ctx.base}/help/tickets', {'subject': subject.text.trim(), 'category': category, 'body': body.text.trim(), 'attachments': atts}));
      if (!mounted) return; setState(() => busy = false);
      if (r != null) { toast(context, 'Ticket created'); Navigator.pop(context, true); }
    }, child: const Text('Create')),
    children: [
      const SizedBox(height: T.s8),
      TextField(controller: subject, decoration: const InputDecoration(labelText: 'Subject')),
      const SizedBox(height: T.s16),
      DropdownButtonFormField<String>(value: category, decoration: const InputDecoration(labelText: 'Category'),
        items: const [('general', 'General'), ('payment', 'Payment'), ('shipping', 'Shipping'), ('other', 'Other')].map((e) => DropdownMenuItem(value: e.$1, child: Text(e.$2))).toList(),
        onChanged: (v) => setState(() => category = v ?? 'general')),
        const SizedBox(height: T.s16),
        Row(children: [
          OutlinedButton.icon(onPressed: uploading || atts.length >= 5 ? null : () async {
            setState(() => uploading = true);
            final a = await pickTicketAttachment(widget.ctx);
            if (mounted) setState(() { uploading = false; if (a != null) atts.add(a); });
          }, icon: const Icon(Icons.attach_file_rounded, size: 16), label: Text(uploading ? 'Uploading...' : 'Attach photo')),
        ]),
        if (atts.isNotEmpty) Padding(padding: const EdgeInsets.only(top: T.s8), child: attachmentChips(atts, (i) => setState(() => atts.removeAt(i)))),
      const SizedBox(height: T.s16),
      TextField(controller: body, maxLines: 5, decoration: const InputDecoration(labelText: 'Describe the problem', alignLabelWithHint: true)),
      if (err != null) Padding(padding: const EdgeInsets.only(top: T.s16), child: Text(err!, style: T.bodySmall.copyWith(color: T.error))),
    ]);
}

class ReportProblemScreen extends StatefulWidget {
  const ReportProblemScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<ReportProblemScreen> createState() => _ReportProblemState();
}

class _ReportProblemState extends State<ReportProblemScreen> {
  String kind = 'payment'; String? orderId; List<Map>? orders; String? err; bool busy = false;
  final desc = TextEditingController();
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final j = await widget.ctx.api.call('GET', '${widget.ctx.base}/orders'); if (mounted) setState(() => orders = (j['orders'] as List).cast<Map>()); }
    catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  @override
  Widget build(BuildContext context) => FormPage(title: 'Report a problem',
    action: FilledButton(onPressed: busy || orderId == null ? null : () async {
      if (desc.text.trim().length < 4) { setState(() => err = 'Describe what went wrong.'); return; }
      setState(() { busy = true; err = null; });
      final r = await guard(context, () => widget.ctx.api.call('POST', '${widget.ctx.base}/help/report-problem', {'kind': kind, 'order_id': orderId, 'description': desc.text.trim(), 'attachments': []}));
      if (!mounted) return; setState(() => busy = false);
      if (r != null) { toast(context, 'Problem reported'); Navigator.pop(context, true); }
    }, child: const Text('Report')),
    children: [
      const SizedBox(height: T.s8),
      Row(children: [
        Expanded(child: RadioListTile<String>(value: 'payment', groupValue: kind, onChanged: (v) => setState(() => kind = v!), title: const Text('Payment', style: T.bodySmall), contentPadding: EdgeInsets.zero)),
        Expanded(child: RadioListTile<String>(value: 'shipping', groupValue: kind, onChanged: (v) => setState(() => kind = v!), title: const Text('Shipping', style: T.bodySmall), contentPadding: EdgeInsets.zero)),
      ]),
      const SizedBox(height: T.s8),
      if (orders == null && err == null) const ListSkeleton(),
      if (orders != null)
        DropdownButtonFormField<String>(value: orderId, decoration: const InputDecoration(labelText: 'Order'), hint: const Text('Pick the order'),
          items: [for (final o in orders!) DropdownMenuItem(value: '${o['id']}', child: Text('#${o['number']} · ${o['customer_name']}', maxLines: 1, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => orderId = v)),
      const SizedBox(height: T.s16),
      TextField(controller: desc, maxLines: 4, decoration: const InputDecoration(labelText: 'What went wrong?', alignLabelWithHint: true)),
      if (err != null) Padding(padding: const EdgeInsets.only(top: T.s16), child: Text(err!, style: T.bodySmall.copyWith(color: T.error))),
    ]);
}

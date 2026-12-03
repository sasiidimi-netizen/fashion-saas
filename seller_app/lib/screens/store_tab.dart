import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

class StoreTab extends StatefulWidget {
  const StoreTab(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<StoreTab> createState() => _StoreState();
}

class _StoreState extends State<StoreTab> {
  int activeProducts = 0;
  bool loaded = false, busy = false;
  Ctx get c => widget.ctx;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final r = await c.api.call('GET', '${c.base}/dashboard?range=today');
      if (mounted) setState(() { activeProducts = (r['setup']['active_products'] as int); loaded = true; });
    } catch (_) { if (mounted) setState(() => loaded = true); }
  }

  Future<void> setStatus(String status) async {
    if (status == 'draft') {
      final ok = await confirmSheet(context, title: 'Unpublish your store?', body: 'Customers will no longer be able to open your store or place orders until you publish again.', confirm: 'Unpublish', cancel: 'Keep live');
      if (!ok) return;
    }
    if (status == 'paused') {
      final ok = await confirmSheet(context, title: 'Pause your store?', body: 'Your storefront shows a short break page and stops taking new orders. Existing customers can still track their orders. Resume anytime.', confirm: 'Pause store', cancel: 'Keep live');
      if (!ok) return;
    }
    setState(() => busy = true);
    final r = await guard(context, () => c.api.call('PATCH', '${c.base}/settings', {'status': status}));
    if (mounted) setState(() => busy = false);
    if (r != null) { await c.reload(); await load(); }
  }

  Future<void> openUrl() async {
    final ok = await launchUrl(Uri.parse(c.publicUrl), mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) toast(context, 'Could not open the browser. Copy the link instead.');
  }

  Widget _check(bool done, String title, String sub, {VoidCallback? onTap}) => InkWell(onTap: done ? null : onTap, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: T.s16, vertical: T.s12),
        child: Row(children: [
          Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: done ? T.success : T.muted, size: 24),
          const SizedBox(width: T.s12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.bodyStrong.copyWith(color: done ? T.text2 : T.text)), if (!done) Text(sub, style: T.caption)])),
          if (!done && onTap != null) const Icon(Icons.chevron_right_rounded, color: T.muted),
        ])));

  @override
  Widget build(BuildContext context) {
    final live = c.published;
    final paused = c.paused;
    final codOk = c.store['cod_enabled'] == true;
    final steps = [activeProducts > 0, codOk];
    final ready = steps.every((x) => x);
    return Scaffold(
      appBar: AppBar(title: const Text('Store', style: T.title), toolbarHeight: 60),
      body: RefreshIndicator(color: T.primary, onRefresh: () async { await c.reload(); await load(); }, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${c.store['name']}', style: T.section)),
            Pill(live ? 'Live' : (paused ? 'Paused' : 'Draft'), tone: live ? Tone.success : Tone.warning, icon: live ? Icons.circle : (paused ? Icons.pause_circle_outline_rounded : Icons.edit_outlined)),
          ]),
          const SizedBox(height: T.s12),
          Container(padding: const EdgeInsets.symmetric(horizontal: T.s12, vertical: T.s12), decoration: BoxDecoration(color: T.canvas, borderRadius: BorderRadius.circular(T.rInput), border: Border.all(color: T.border)),
              child: Row(children: [const Icon(Icons.link_rounded, size: 18, color: T.text2), const SizedBox(width: 8), Expanded(child: Text(c.publicUrl, style: T.bodySmall.copyWith(color: T.text), maxLines: 1, overflow: TextOverflow.ellipsis))])),
          const SizedBox(height: T.s12),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async { await Clipboard.setData(ClipboardData(text: c.publicUrl)); if (context.mounted) toast(context, 'Store link copied'); },
                icon: const Icon(Icons.copy_rounded, size: 18), label: const Text('Copy link'))),
            const SizedBox(width: T.s8),
            Expanded(child: OutlinedButton.icon(onPressed: live ? openUrl : null, icon: const Icon(Icons.open_in_new_rounded, size: 18), label: const Text('Preview'))),
          ]),
          const SizedBox(height: T.s8),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: () => Share.share('Shop at ${c.store['name']}: ${c.publicUrl}', subject: '${c.store['name']}'),
                icon: const Icon(Icons.share_rounded, size: 18), label: const Text('Share'))),
            const SizedBox(width: T.s8),
            Expanded(child: OutlinedButton.icon(onPressed: () => showDialog(context: context, builder: (x) => AlertDialog(
                title: const Text('Store QR code'),
                content: SizedBox(width: 240, height: 240, child: Center(child: QrImageView(data: c.publicUrl, size: 220))),
                actions: [TextButton(onPressed: () => Navigator.pop(x), child: const Text('Close'))])),
                icon: const Icon(Icons.qr_code_rounded, size: 18), label: const Text('QR code'))),
          ]),
          if (!live) const Padding(padding: EdgeInsets.only(top: T.s8), child: Text('Preview opens once the store is live.', style: T.caption)),
        ])),
        const SectionTitle('Launch checklist'),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          _check(activeProducts > 0, 'Add an active product', 'Customers need something to buy', onTap: () => c.goTab(2)),
          const Divider(),
          _check(codOk, 'Enable cash on delivery', 'Online payments are not connected yet', onTap: () => c.goTab(4)),
          const Divider(),
          _check(live, 'Publish your store', ready ? 'Everything is ready' : 'Finish the steps above first'),
        ])),
        const SizedBox(height: T.s16),
        if (!live && !paused) FilledButton(onPressed: busy || !ready ? null : () => setStatus('published'), child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Text('Publish store'))
        else if (paused) ...[
          FilledButton(onPressed: busy ? null : () => setStatus('published'), child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Text('Resume store')),
          const SizedBox(height: T.s8),
          OutlinedButton(onPressed: busy ? null : () => setStatus('draft'), child: const Text('Unpublish store')),
        ] else ...[
          OutlinedButton(onPressed: busy ? null : () => setStatus('paused'), child: const Text('Pause store')),
          const SizedBox(height: T.s8),
          TextButton(onPressed: busy ? null : () => setStatus('draft'), child: const Text('Unpublish store')),
        ],
        if (!live && !paused && !ready && loaded) const Padding(padding: EdgeInsets.only(top: T.s8), child: Text('Complete the checklist to publish.', style: T.caption)),
        if (paused) const Padding(padding: EdgeInsets.only(top: T.s8), child: Text('Customers see a short break page. Order tracking still works.', style: T.caption)),
      ])),
    );
  }
}

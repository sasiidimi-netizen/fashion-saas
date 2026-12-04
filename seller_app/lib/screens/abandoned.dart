import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

/// Abandoned checkouts: shoppers who typed their phone at checkout but did not
/// order. A list only. Nothing is ever sent to them from the app.
class AbandonedScreen extends StatefulWidget {
  const AbandonedScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<AbandonedScreen> createState() => _AbandonedState();
}

class _AbandonedState extends State<AbandonedScreen> {
  List<Map<String, dynamic>>? rows;
  String? loadErr;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final j = Map<String, dynamic>.from(await widget.ctx.api.call('GET', '${widget.ctx.base}/abandoned-checkouts') as Map);
      rows = [for (final r in (j['checkouts'] as List)) Map<String, dynamic>.from(r as Map)];
      if (mounted) setState(() {});
    } catch (e) { if (mounted) setState(() => loadErr = friendly(e)); }
  }

  Future<void> _dismiss(Map<String, dynamic> r) async {
    final res = await guard(context, () => widget.ctx.api.call('DELETE', '${widget.ctx.base}/abandoned-checkouts/${r['id']}'));
    if (res != null && mounted) { toast(context, 'Removed from the list'); load(); }
  }

  @override
  Widget build(BuildContext context) {
    if (rows == null) {
      return Scaffold(appBar: AppBar(title: const Text('Abandoned checkouts')), body: loadErr != null ? ErrorState(loadErr!, onRetry: () { setState(() => loadErr = null); load(); }) : const ListSkeleton());
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Abandoned checkouts')),
      body: SafeArea(child: ListView(
      padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24),
      children: [
        const Text('People who started checkout and left without ordering. You can call them yourself or create a draft order for them.', style: T.caption),
        const SizedBox(height: T.s12),
        if (rows!.isEmpty)
          const AppCard(child: Padding(padding: EdgeInsets.symmetric(vertical: T.s20), child: Center(child: Text('No abandoned checkouts.', style: T.caption))))
        else
          for (final r in rows!) Padding(
            padding: const EdgeInsets.only(bottom: T.s12),
            child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${r['name']}'.isEmpty ? 'Unnamed shopper' : '${r['name']}', style: T.bodyStrong)),
                Text(shortDate('${r['last_seen_at']}'), style: T.caption),
              ]),
              Text('${r['phone']}', style: T.caption),
              const SizedBox(height: T.s8),
              for (final l in (r['lines'] as List)) Text('${l['qty']} × ${l['title']}${'${l['variant']}'.isEmpty ? '' : ' (${l['variant']})'}'),
              const SizedBox(height: T.s4),
              Text('Cart value ${rupees(r['subtotal_paise'] as num)}', style: T.bodyStrong),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _dismiss(r), child: const Text('Remove'))),
            ])),
          ),
      ],
    )));
  }
}

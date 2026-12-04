import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

/// Product reviews: shoppers submit on the storefront, the seller approves or
/// rejects here. Only approved reviews show on product pages.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<ReviewsScreen> createState() => _ReviewsState();
}

class _ReviewsState extends State<ReviewsScreen> {
  List<Map<String, dynamic>>? rows;
  Map<String, dynamic> counts = {};
  String filter = 'pending';
  String? loadErr;
  bool busy = false;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final j = Map<String, dynamic>.from(await widget.ctx.api.call('GET', '${widget.ctx.base}/reviews?status=$filter') as Map);
      rows = [for (final r in (j['reviews'] as List)) Map<String, dynamic>.from(r as Map)];
      counts = Map<String, dynamic>.from(j['counts'] as Map? ?? {});
      loadErr = null;
      if (mounted) setState(() {});
    } catch (e) { if (mounted) setState(() => loadErr = friendly(e)); }
  }

  Future<void> _set(Map<String, dynamic> r, String status) async {
    setState(() => busy = true);
    final res = await guard(context, () => widget.ctx.api.call('PATCH', '${widget.ctx.base}/reviews/${r['id']}', {'status': status}));
    if (!mounted) return;
    setState(() => busy = false);
    if (res != null) { toast(context, status == 'approved' ? 'Review approved' : status == 'rejected' ? 'Review hidden' : 'Moved to pending'); load(); }
  }

  Widget _stars(int n) => Text('${'★' * n}${'☆' * (5 - n)}', style: const TextStyle(fontSize: 16, letterSpacing: 2, color: T.ink));

  @override
  Widget build(BuildContext context) {
    if (rows == null) {
      return Scaffold(appBar: AppBar(title: const Text('Reviews')), body: loadErr != null ? ErrorState(loadErr!, onRetry: () { setState(() => loadErr = null); load(); }) : const ListSkeleton());
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Reviews')),
      body: SafeArea(child: ListView(
      padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24),
      children: [
        const Text('Shoppers can review products on your store. Approve a review to show it on the product page.', style: T.caption),
        const SizedBox(height: T.s12),
        Wrap(spacing: T.s8, children: [
          for (final f in const ['pending', 'approved', 'rejected'])
            ChoiceChip(
              label: Text('${f == 'pending' ? 'Pending' : f == 'approved' ? 'Approved' : 'Hidden'} (${counts[f] ?? 0})'),
              selected: filter == f,
              onSelected: (_) { setState(() { filter = f; rows = null; }); load(); },
            ),
        ]),
        const SizedBox(height: T.s12),
        if (rows!.isEmpty)
          AppCard(child: Padding(padding: const EdgeInsets.symmetric(vertical: T.s20), child: Center(child: Text(filter == 'pending' ? 'No reviews waiting.' : 'Nothing here.', style: T.caption))))
        else
          for (final r in rows!) Padding(
            padding: const EdgeInsets.only(bottom: T.s12),
            child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: _stars((r['rating'] as num).toInt())), Text(shortDate('${r['created_at']}'), style: T.caption)]),
              const SizedBox(height: T.s4),
              Text('${r['author']}', style: T.bodyStrong),
              Text('on ${r['product_title']}', style: T.caption),
              if ('${r['body']}'.isNotEmpty) ...[const SizedBox(height: T.s8), Text('${r['body']}')],
              const SizedBox(height: T.s12),
              Row(children: [
                if (r['status'] != 'approved') Expanded(child: FilledButton(onPressed: busy ? null : () => _set(r, 'approved'), child: const Text('Approve'))),
                if (r['status'] != 'approved' && r['status'] != 'rejected') const SizedBox(width: T.s8),
                if (r['status'] != 'rejected') Expanded(child: OutlinedButton(onPressed: busy ? null : () => _set(r, 'rejected'), child: Text(r['status'] == 'approved' ? 'Hide' : 'Reject'))),
              ]),
            ])),
          ),
      ],
    )));
  }
}

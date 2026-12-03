import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

String _date(dynamic iso) => '$iso'.length >= 10 ? '$iso'.substring(0, 10) : '$iso';

IconData _icon(String kind) => switch (kind) {
      'new_order' => Icons.shopping_bag_outlined,
      'payment_paid' => Icons.payments_outlined,
      'payment_failed' => Icons.error_outline_rounded,
      'low_stock' => Icons.inventory_2_outlined,
      'shipment' => Icons.local_shipping_outlined,
      'return_update' => Icons.assignment_return_outlined,
      'subscription' => Icons.workspace_premium_outlined,
      _ => Icons.notifications_outlined,
    };

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<NotificationsScreen> createState() => _NotifState();
}

class _NotifState extends State<NotificationsScreen> {
  Map? data, prefs, templates;
  String? err;
  Ctx get c => widget.ctx;

  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await c.api.call('GET', '${c.base}/notifications');
      final pr = await c.api.call('GET', '${c.base}/notification-prefs');
      final tp = await c.api.call('GET', '${c.base}/notification-templates');
      if (mounted) setState(() { data = j; prefs = pr; templates = tp; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  @override
  Widget build(BuildContext context) {
    if (data == null) return Scaffold(appBar: AppBar(title: const Text('Notifications')), body: err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton());
    final rows = (data!['notifications'] as List).cast<Map>();
    final disabled = ((prefs?['disabled']) as List? ?? []).map((e) => '$e').toSet();
    final kinds = ((prefs?['kinds']) as List? ?? []).map((e) => '$e');
    final tpl = ((templates?['templates']) as List? ?? []).cast<Map>();
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications'), actions: [
        if (rows.any((n) => n['read_at'] == null))
          TextButton(onPressed: () async { await guard(context, () => c.api.call('POST', '${c.base}/notifications/read-all')); load(); }, child: const Text('Mark all read')),
      ]),
      body: RefreshIndicator(color: T.primary, onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
        if (rows.isEmpty)
          const EmptyState(icon: Icons.notifications_none_rounded, title: 'Nothing yet', body: 'New orders, payments, low stock and return updates appear here.')
        else
          AppCard(padding: EdgeInsets.zero, child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              () { final n = rows[i]; final unread = n['read_at'] == null;
                return ListTile(
                  leading: Icon(_icon('${n['kind']}'), color: unread ? T.primary : T.muted),
                  title: Text('${n['title']}', style: unread ? T.bodyStrong : T.bodySmall),
                  subtitle: Text('${n['body']}${'${n['body']}'.isEmpty ? '' : ' · '}${_date(n['created_at'])}', style: T.caption),
                  trailing: unread ? const Icon(Icons.circle, size: 8, color: T.primary) : null,
                  onTap: unread ? () async { await c.api.call('POST', '${c.base}/notifications/${n['id']}/read'); load(); } : null,
                ); }(),
            ],
          ])),
        const SectionTitle('Alert preferences'),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (var i = 0; i < kinds.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            SwitchListTile(dense: true, value: !disabled.contains(kinds.elementAt(i)), onChanged: (v) async {
              final kind = kinds.elementAt(i);
              final next = {for (final k in disabled) k: false};
              if (v) next.remove(kind); else next[kind] = false;
              await guard(context, () => c.api.call('PUT', '${c.base}/notification-prefs', {'prefs': next}));
              load();
            }, title: Text(_label(kinds.elementAt(i)), style: T.bodySmall)),
          ],
        ])),
        const SectionTitle('Customer message templates'),
        AppCard(padding: EdgeInsets.zero, child: Column(children: [
          for (var i = 0; i < tpl.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              title: Text('${tpl[i]['label']}', style: T.bodyStrong),
              subtitle: Text('${tpl[i]['preview']}', style: T.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: TextButton(onPressed: () async {
                final r = await guard(context, () => c.api.call('POST', '${c.base}/notification-templates/${tpl[i]['kind']}/test'));
                if (r != null) toast(context, 'Test message logged');
              }, child: const Text('Test')),
            ),
          ],
        ])),
        const SizedBox(height: T.s12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: T.info), const SizedBox(width: 8),
          Expanded(child: Text('${templates?['note'] ?? ''}', style: T.caption)),
        ]),
      ])),
    );
  }

  String _label(String k) => switch (k) {
        'new_order' => 'New orders', 'payment_paid' => 'Payments received', 'payment_failed' => 'Payment failures',
        'low_stock' => 'Low stock', 'shipment' => 'Shipment updates', 'return_update' => 'Returns and exchanges',
        'subscription' => 'Subscription and billing', 'integration' => 'Integration problems', _ => k,
      };
}

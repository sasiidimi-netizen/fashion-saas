import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import 'shell.dart';

String _date(dynamic iso) => '$iso'.length >= 10 ? '$iso'.substring(0, 10) : '$iso';

class TeamScreen extends StatefulWidget {
  const TeamScreen(this.ctx, {super.key});
  final Ctx ctx;
  @override
  State<TeamScreen> createState() => _TeamState();
}

class _TeamState extends State<TeamScreen> {
  List? members, invites;
  Map? roles;
  String? err;
  Ctx get c => widget.ctx;
  String get myRole => '${c.store['role']}';

  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final j = await c.api.call('GET', '${c.base}/staff');
      final rr = await c.api.call('GET', '${c.base}/staff/roles');
      if (mounted) setState(() { members = j['members'] as List; invites = j['invites'] as List; roles = rr['roles'] as Map; err = null; });
    } catch (e) { if (mounted) setState(() => err = friendly(e)); }
  }

  Color _roleColor(String r) => r == 'owner' ? T.primary : r == 'manager' ? T.info : T.muted;

  Future<void> _memberActions(Map m) async {
    if (myRole != 'owner' || m['role'] == 'owner') return;
    await showModalBottomSheet(context: context, showDragHandle: true, builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.swap_horiz_rounded), title: Text('Make ${m['role'] == 'manager' ? 'staff' : 'manager'}'),
          onTap: () async {
            Navigator.pop(ctx);
            final to = m['role'] == 'manager' ? 'staff' : 'manager';
            final ok = await guard(context, () => c.api.call('PATCH', '${c.base}/staff/${m['user_id']}', {'role': to}));
            if (ok != null) { toast(context, 'Role changed to $to'); load(); }
          }),
      ListTile(leading: const Icon(Icons.person_remove_outlined, color: T.error), title: const Text('Remove from store', style: TextStyle(color: T.error)),
          onTap: () async {
            Navigator.pop(ctx);
            final ok = await confirmSheet(context, title: 'Remove ${m['name'] ?? m['email']}?', body: 'They will lose access to this store immediately. This does not delete their account.', confirm: 'Remove', destructive: true);
            if (!ok) return;
            final r = await guard(context, () => c.api.call('DELETE', '${c.base}/staff/${m['user_id']}'));
            if (r != null) { toast(context, 'Removed'); load(); }
          }),
    ])));
  }

  Future<void> _inviteSheet() async {
    final contact = TextEditingController();
    String role = 'staff';
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        final perm = roles?[role] as Map?;
        return Padding(padding: EdgeInsets.fromLTRB(T.inset, 0, T.inset, MediaQuery.of(ctx).viewInsets.bottom + T.s24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Invite to your team', style: T.title), const SizedBox(height: T.s4),
          const Text('They get a link to accept. The link expires in 7 days.', style: T.caption), const SizedBox(height: T.s16),
          TextField(controller: contact, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email or phone number', hintText: 'name@example.com or 98765 43210')),
          const SizedBox(height: T.s16),
          const Text('Role', style: T.bodyStrong), const SizedBox(height: T.s8),
          Row(children: ['staff', if (myRole == 'owner') 'manager'].map((r) => Padding(padding: const EdgeInsets.only(right: T.s8), child: ChoiceChip(label: Text(r == 'staff' ? 'Staff' : 'Manager'), selected: role == r, onSelected: (_) => setS(() => role = r)))).toList()),
          if (perm != null) ...[
            const SizedBox(height: T.s16),
            Container(decoration: BoxDecoration(color: T.tint, borderRadius: BorderRadius.circular(16)), padding: const EdgeInsets.all(T.s16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${perm['label']} can:', style: T.bodyStrong), const SizedBox(height: T.s4),
              ...(perm['can'] as List).map((x) => Padding(padding: const EdgeInsets.only(top: 2), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.check_rounded, size: 16, color: T.primary), const SizedBox(width: 6), Expanded(child: Text('$x', style: T.bodySmall))]))),
              const SizedBox(height: T.s8),
              Text('Cannot:', style: T.bodyStrong), const SizedBox(height: T.s4),
              ...(perm['cannot'] as List).map((x) => Padding(padding: const EdgeInsets.only(top: 2), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.close_rounded, size: 16, color: T.error), const SizedBox(width: 6), Expanded(child: Text('$x', style: T.bodySmall))]))),
            ])),
          ],
          const SizedBox(height: T.s20),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send invite'))),
        ]));
      }));
    if (ok != true || !mounted) return;
    final r = await guard(context, () => c.api.call('POST', '${c.base}/staff/invites', {'contact': contact.text.trim(), 'role': role}));
    if (r == null || !mounted) return;
    load();
    await showModalBottomSheet(context: context, showDragHandle: true, builder: (ctx) => Padding(padding: const EdgeInsets.fromLTRB(T.inset, 0, T.inset, T.s24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Invite created', style: T.title), const SizedBox(height: T.s8),
      Text('Share this code with ${r['contact']} (email and SMS sending are not connected yet):', style: T.bodySmall), const SizedBox(height: T.s12),
      Container(decoration: BoxDecoration(color: T.tint, borderRadius: BorderRadius.circular(16)), padding: const EdgeInsets.all(T.s16), child: Row(children: [
        Expanded(child: SelectableText('${r['accept_token']}', style: T.bodyStrong)),
        IconButton(tooltip: 'Copy', icon: const Icon(Icons.copy_rounded), onPressed: () { Clipboard.setData(ClipboardData(text: '${r['accept_token']}')); toast(ctx, 'Copied'); }),
      ])),
      const SizedBox(height: T.s8),
      const Text('They sign in or create an account in the seller app, then enter this code. It expires in 7 days.', style: T.caption),
    ])));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Team')),
        floatingActionButton: (myRole == 'owner' || myRole == 'manager')
            ? FloatingActionButton.extended(onPressed: _inviteSheet, icon: const Icon(Icons.person_add_alt_rounded), label: const Text('Invite')) : null,
        body: members == null
            ? (err != null ? ErrorState(err!, onRetry: load) : const ListSkeleton())
            : RefreshIndicator(color: T.primary, onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s8, T.inset, T.s24), children: [
                const SectionTitle('Members'),
                AppCard(padding: EdgeInsets.zero, child: Column(children: [
                  for (var i = 0; i < members!.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    () { final m = members![i] as Map; final role = '${m['role']}';
                      return ListTile(
                        onTap: () => _memberActions(m),
                        leading: CircleAvatar(backgroundColor: T.tint, foregroundColor: T.primary, child: Text(() { final n = '${m['name'] ?? ''}'.isEmpty ? '${m['email']}' : '${m['name']}'; return n.isEmpty ? '?' : n[0].toUpperCase(); }())),
                        title: Text('${m['name'] ?? ''}'.isEmpty ? '${m['email']}' : '${m['name']}', style: T.bodyStrong),
                        subtitle: Text('${m['email']}${m['last_login_at'] != null ? ' · last sign-in ${_date(m['last_login_at'])}' : ''} · ${m['active_sessions']} session${m['active_sessions'] == 1 ? '' : 's'}', style: T.caption),
                        trailing: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: _roleColor(role).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                            child: Text(role, style: T.caption.copyWith(color: _roleColor(role), fontWeight: FontWeight.w600))),
                      ); }(),
                  ],
                ])),
                if ((invites ?? []).isNotEmpty) ...[
                  const SectionTitle('Invites'),
                  AppCard(padding: EdgeInsets.zero, child: Column(children: [
                    for (var i = 0; i < invites!.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      () { final v = invites![i] as Map; final st = '${v['status']}';
                        return ListTile(
                          leading: Icon(st == 'pending' ? Icons.mail_outline_rounded : st == 'accepted' ? Icons.check_circle_outline_rounded : Icons.cancel_outlined, color: st == 'pending' ? T.info : T.muted),
                          title: Text('${v['contact']}', style: T.bodyStrong),
                          subtitle: Text('${v['role']} · $st${st == 'pending' ? ' · expires ${_date(v['expires_at'])}' : ''}', style: T.caption),
                          trailing: st == 'pending' && (myRole == 'owner' || (myRole == 'manager' && v['role'] == 'staff'))
                              ? TextButton(onPressed: () async {
                                  final ok = await confirmSheet(context, title: 'Revoke invite?', body: 'The link sent to ${v['contact']} will stop working.', confirm: 'Revoke', destructive: true);
                                  if (!ok) return;
                                  final r = await guard(context, () => c.api.call('POST', '${c.base}/staff/invites/${v['id']}/revoke'));
                                  if (r != null) { toast(context, 'Invite revoked'); load(); }
                                }, child: const Text('Revoke'))
                              : null,
                        ); }(),
                    ],
                  ])),
                ],
                const SizedBox(height: T.s16),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: T.info), const SizedBox(width: 8),
                  const Expanded(child: Text('The store owner always keeps full control and cannot be removed. Every team change is recorded in the activity log.', style: T.caption)),
                ]),
              ])),
      );
}

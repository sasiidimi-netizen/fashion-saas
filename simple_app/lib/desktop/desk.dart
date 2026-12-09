import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import '../home.dart';
import '../i18n.dart';
import '../planlock.dart';
import '../products.dart';
import '../settings.dart';
import '../theme.dart';

/// Browser and desktop get a real desktop layout; phones keep the tab bar.
bool deskLayout(BuildContext c) => kIsWeb && MediaQuery.sizeOf(c).width >= 900;

const _bg = Color(0xFFF6F6F6);
const _cardLine = Color(0xFFECECEC);
const _soft = Color(0xFFF4F4F4);

/// ₹82,300 - Indian grouping, no decimals when the amount is whole.
String inr(num paise) {
  final rupees = (paise / 100).round();
  final neg = rupees < 0;
  final s = rupees.abs().toString();
  String out;
  if (s.length <= 3) {
    out = s;
  } else {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    out = '${parts.join(',')},$last3';
  }
  return '${neg ? '-' : ''}₹$out';
}

String _two(int n) => n.toString().padLeft(2, '0');

/// "9 Dec, 11:39" from an ISO timestamp.
String shortDate(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]}, ${_two(d.hour)}:${_two(d.minute)}';
}

String _group(String status) => switch (status) {
      'new' => 'new',
      'preparing' || 'ready' => 'confirmed',
      'on_the_way' => 'shipped',
      'delivered' => 'done',
      'cancelled' => 'cancelled',
      'returned' => 'returned',
      _ => 'confirmed',
    };

String statusLabel(String status) => switch (_group(status)) {
      'new' => 'Pending',
      'confirmed' => 'Confirmed',
      'shipped' => 'Shipped',
      'done' => 'Delivered',
      'cancelled' => 'Cancelled',
      _ => 'Returned',
    };

Color statusInk(String status) => switch (_group(status)) {
      'new' => const Color(0xFF8A5A00),
      'confirmed' => const Color(0xFF046B51),
      'shipped' => const Color(0xFF00527C),
      'done' => const Color(0xFF046B51),
      'cancelled' => const Color(0xFF8E0B21),
      _ => const Color(0xFF6B4E00),
    };

Color statusTint(String status) => switch (_group(status)) {
      'new' => const Color(0xFFFFF4DC),
      'confirmed' => const Color(0xFFE4F5EE),
      'shipped' => const Color(0xFFE3EFF7),
      'done' => const Color(0xFFE4F5EE),
      'cancelled' => const Color(0xFFFBE7EA),
      _ => const Color(0xFFFBF0DC),
    };

/// A white panel: the only surface the desktop screens use.

String? _imgOf(Map p) {
  final t = (p['thumb_url'] as String?)?.trim() ?? '';
  if (t.isNotEmpty) return t;
  final i = (p['image_url'] as String?)?.trim() ?? '';
  return i.isEmpty ? null : i;
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(22), this.width});
  final Widget child;
  final EdgeInsets padding;
  final double? width;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _cardLine),
          boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 18, offset: Offset(0, 4))],
        ),
        child: child,
      );
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: statusTint(status), borderRadius: BorderRadius.circular(20)),
        child: Text(statusLabel(status), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: statusInk(status), letterSpacing: 0.1)),
      );
}

class Desk extends StatefulWidget {
  const Desk(this.shop, {super.key});
  final Shop shop;
  @override
  State<Desk> createState() => _DeskState();
}

class _DeskState extends State<Desk> {
  int ix = 0;

  static const _nav = [
    (Icons.grid_view_rounded, 'Home'),
    (Icons.checkroom_outlined, 'Products'),
    (Icons.receipt_long_outlined, 'Orders'),
    (Icons.settings_outlined, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final s = widget.shop;
    return Scaffold(
      backgroundColor: _bg,
      body: Row(children: [
        _Sidebar(
          shop: s,
          index: ix,
          onTap: (i) {
            setState(() => ix = i);
            s.tab = i;
            s.tick.value++;
          },
        ),
        Expanded(
          child: ValueListenableBuilder<bool>(
            valueListenable: s.locked,
            builder: (_, locked, _) {
              if (locked) return Center(child: SingleChildScrollView(child: SizedBox(width: 420, child: Panel(child: PlanLock(s)))));
              return switch (ix) {
                0 => DeskHome(s, onOpenOrders: () => setState(() { ix = 2; s.tab = 2; })),
                1 => DeskProducts(s),
                2 => DeskOrders(s),
                _ => DeskSettings(s),
              };
            },
          ),
        ),
      ]),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.shop, required this.index, required this.onTap});
  final Shop shop;
  final int index;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 252,
      decoration: const BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: _cardLine))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(9)),
              alignment: Alignment.center,
              child: const Text('S', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 10),
            const Text('SHOPMATE', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 2.2)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(shop.name.isEmpty ? 'Your shop' : shop.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(shop.url.replaceFirst('https://', ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: mut)),
          ]),
        ),
        const Divider(height: 1, color: _cardLine),
        const SizedBox(height: 12),
        for (var i = 0; i < _DeskState._nav.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onTap(i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(color: index == i ? _soft : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Icon(_DeskState._nav[i].$1, size: 19, color: index == i ? ink : mut),
                  const SizedBox(width: 12),
                  Text(_DeskState._nav[i].$2, style: TextStyle(fontSize: 14.5, fontWeight: index == i ? FontWeight.w700 : FontWeight.w500, color: index == i ? ink : mut)),
                ]),
              ),
            ),
          ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: OutlinedButton.icon(
            onPressed: () => openPage(Uri.parse(shop.url)),
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text('View shop'),
            style: OutlinedButton.styleFrom(foregroundColor: ink, side: const BorderSide(color: _cardLine), minimumSize: const Size.fromHeight(42), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
          child: TextButton(
            onPressed: () async {
              await shop.api.logout();
              if (context.mounted) toast(context, 'Signed out');
            },
            child: const Text('Log out', style: TextStyle(color: mut, fontSize: 13)),
          ),
        ),
      ]),
    );
  }
}

/// Page heading: big title, quiet subtitle, actions on the right.
class _Head extends StatelessWidget {
  const _Head({required this.title, required this.sub, this.actions = const []});
  final String title, sub;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
            const SizedBox(height: 4),
            Text(sub, style: const TextStyle(fontSize: 14, color: mut)),
          ]),
        ),
        ...actions,
      ]);
}

Widget _primary(String label, VoidCallback? onTap, {IconData? icon}) => FilledButton.icon(
      onPressed: onTap,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18),
      label: Text(label),
      style: FilledButton.styleFrom(backgroundColor: ink, foregroundColor: Colors.white, minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
    );

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.sub, required this.icon});
  final String label, value, sub;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Panel(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(label.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: mut))),
              Icon(icon, size: 17, color: const Color(0xFFB4B4B4)),
            ]),
            const SizedBox(height: 12),
            Text(value, style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
            const SizedBox(height: 3),
            Text(sub, style: const TextStyle(fontSize: 13, color: mut)),
          ]),
        ),
      );
}

class DeskHome extends StatefulWidget {
  const DeskHome(this.shop, {super.key, this.onOpenOrders});
  final Shop shop;
  final VoidCallback? onOpenOrders;
  @override
  State<DeskHome> createState() => _DeskHomeState();
}

class _DeskHomeState extends State<DeskHome> {
  Map? dash, lite;
  List orders = const [];
  String? err;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final s = widget.shop;
    try {
      final r = await Future.wait([
        s.api.call('GET', '${s.base}/lite'),
        s.api.call('GET', '${s.base}/lite/dashboard'),
        s.api.call('GET', '${s.base}/lite/orders'),
      ]);
      if (!mounted) return;
      setState(() {
        lite = r[0] as Map;
        dash = r[1] as Map;
        orders = ((r[2] as Map)['orders'] as List?) ?? const [];
        loading = false;
        err = null;
      });
    } catch (e) {
      if (mounted) setState(() { loading = false; err = errText(e); });
    }
  }

  int get _waiting => orders.where((o) => _group('${(o as Map)['status']}') == 'new' || _group('${o['status']}') == 'confirmed').length;

  @override
  Widget build(BuildContext context) {
    final s = widget.shop;
    if (loading) return const Center(child: CircularProgressIndicator(color: ink));
    if (err != null) return Center(child: Text(err!, style: const TextStyle(color: mut)));
    final d = dash ?? const {};
    final today = (d['today'] as Map?) ?? const {};
    final week = (d['week'] as Map?) ?? const {};
    final trend = ((d['trend'] as List?) ?? const []).cast<Map>();
    final recent = ((d['recent'] as List?) ?? const []).cast<Map>();
    final top = ((d['top_products'] as List?) ?? const []).cast<Map>();
    final plan = (lite?['plan'] as Map?) ?? const {};
    final maxN = trend.fold<int>(1, (a, t) => (t['n'] as num? ?? 0).toInt() > a ? (t['n'] as num).toInt() : a);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(34, 30, 34, 34),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Head(
          title: 'Home',
          sub: 'How ${s.name.isEmpty ? 'your shop' : s.name} is doing today',
          actions: [
            OutlinedButton.icon(
              onPressed: () => openPage(Uri.parse(s.url)),
              icon: const Icon(Icons.storefront_outlined, size: 18),
              label: const Text('View shop'),
              style: OutlinedButton.styleFrom(foregroundColor: ink, side: const BorderSide(color: _cardLine), minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            ),
            const SizedBox(width: 10),
            _primary('Share shop link', () async => toast(context, 'Link copied: ${s.url}'), icon: Icons.link_rounded),
          ],
        ),
        const SizedBox(height: 24),
        Row(children: [
          _Stat(label: 'Today', value: inr((today['total_paise'] as num?) ?? 0), sub: '${today['orders'] ?? 0} orders', icon: Icons.today_rounded),
          const SizedBox(width: 16),
          _Stat(label: 'This week', value: inr((week['total_paise'] as num?) ?? 0), sub: '${week['orders'] ?? 0} orders', icon: Icons.insights_rounded),
          const SizedBox(width: 16),
          _Stat(label: 'All orders', value: '${d['total_orders'] ?? 0}', sub: '${d['counted_orders'] ?? 0} counted for sales', icon: Icons.receipt_long_outlined),
          const SizedBox(width: 16),
          _Stat(label: 'Needs you', value: '$_waiting', sub: _waiting == 1 ? 'order to confirm or pack' : 'orders to confirm or pack', icon: Icons.bolt_rounded),
        ]),
        const SizedBox(height: 18),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            flex: 3,
            child: Column(children: [
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Last 7 days', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 150,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      for (final t in trend)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                              Text('${t['n'] ?? 0}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: mut)),
                              const SizedBox(height: 6),
                              Container(
                                height: 12 + 96 * ((t['n'] as num? ?? 0) / maxN),
                                decoration: BoxDecoration(
                                  color: (t['n'] as num? ?? 0) == 0 ? const Color(0xFFEDEDED) : ink,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text('${t['day']}'.split('-').last, style: const TextStyle(fontSize: 11, color: mut)),
                            ]),
                          ),
                        ),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 18),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Expanded(child: Text('Recent orders', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                    TextButton(onPressed: widget.onOpenOrders, child: const Text('See all', style: TextStyle(fontSize: 13, color: mut))),
                  ]),
                  const SizedBox(height: 6),
                  if (recent.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 26), child: Text('No orders yet. Share your shop link to get the first one.', style: TextStyle(color: mut)))
                  else
                    for (final o in recent.take(6))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(children: [
                          SizedBox(width: 58, child: Text('#${o['number']}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
                          Expanded(child: Text('${o['customer_name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5))),
                          SizedBox(width: 110, child: Text(shortDate('${o['created_at'] ?? ''}'), style: const TextStyle(fontSize: 12.5, color: mut))),
                          SizedBox(width: 96, child: Text(inr((o['total_paise'] as num?) ?? 0), textAlign: TextAlign.right, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
                          const SizedBox(width: 14),
                          StatusPill('${o['status'] ?? ''}'),
                        ]),
                      ),
                ]),
              ),
            ]),
          ),
          const SizedBox(width: 18),
          SizedBox(
            width: 320,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Your shop', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 14),
                  Row(children: [
                    Container(width: 44, height: 44, decoration: BoxDecoration(color: _soft, borderRadius: BorderRadius.circular(10), image: (lite?['store']?['logo_url'] as String?) != null ? DecorationImage(image: NetworkImage('${lite!['store']['logo_url']}'), fit: BoxFit.cover) : null), alignment: Alignment.center, child: (lite?['store']?['logo_url'] as String?) == null ? Text((s.name.isEmpty ? 'S' : s.name[0]).toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800)) : null),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.name.isEmpty ? 'Your shop' : s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text('${lite?['store']?['status'] ?? ''}', style: const TextStyle(fontSize: 12, color: mut)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(color: _soft, borderRadius: BorderRadius.circular(9)),
                    child: Row(children: [
                      const Icon(Icons.link_rounded, size: 15, color: mut),
                      const SizedBox(width: 8),
                      Expanded(child: Text(s.url.replaceFirst('https://', ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: _primary('Open shop', () => openPage(Uri.parse(s.url)), icon: Icons.open_in_new_rounded)),
                ]),
              ),
              const SizedBox(height: 18),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Best sellers', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  if (top.isEmpty)
                    const Text('No sales yet.', style: TextStyle(color: mut, fontSize: 13))
                  else
                    for (final p in top)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(children: [
                          Expanded(child: Text('${p['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5))),
                          Text('${p['qty'] ?? 0} sold', style: const TextStyle(fontSize: 12.5, color: mut)),
                        ]),
                      ),
                ]),
              ),
              const SizedBox(height: 18),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Plan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text(
                    '${plan['state'] == 'paid' ? 'Paid plan' : plan['code'] == 'lite' ? 'Free plan' : plan['state'] == 'trial' ? 'Free trial' : 'No plan'}${(plan['state'] == 'trial' && (plan['days_left'] as num? ?? 0) > 0) ? ' · ${plan['days_left']} days left' : ''}',
                    style: const TextStyle(fontSize: 13.5, color: mut),
                  ),
                ]),
              ),
            ]),
          ),
        ]),
      ]),
    );
  }
}

class DeskSettings extends StatelessWidget {
  const DeskSettings(this.shop, {super.key});
  final Shop shop;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(34, 30, 34, 34),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: SizedBox(
                // SettingsTab is a ListView and scrolls itself, so it needs a bounded height here.
                height: (MediaQuery.sizeOf(context).height - 150).clamp(420.0, 2000.0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(color: Colors.white, child: SettingsTab(shop)),
                ),
              ),
            ),
          ),
        ]),
      );
}

class DeskOrders extends StatefulWidget {
  const DeskOrders(this.shop, {super.key});
  final Shop shop;
  @override
  State<DeskOrders> createState() => _DeskOrdersState();
}

class _DeskOrdersState extends State<DeskOrders> {
  List<Map> orders = const [];
  bool loading = true;
  String? err;
  String filter = 'all';
  String q = '';
  String? sel;
  String? busyId;
  final search = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final s = widget.shop;
    try {
      final r = await s.api.call('GET', '${s.base}/lite/orders');
      if (!mounted) return;
      setState(() {
        orders = (((r as Map)['orders'] as List?) ?? const []).cast<Map>();
        loading = false;
        err = null;
        if (sel != null && !orders.any((o) => o['id'] == sel)) sel = null;
      });
    } catch (e) {
      if (mounted) setState(() { loading = false; err = errText(e); });
    }
  }

  Future<void> setStatus(Map o, String status) async {
    final s = widget.shop;
    setState(() => busyId = '${o['id']}');
    try {
      await s.api.call('POST', '${s.base}/lite/orders/${o['id']}/status', {'status': status});
      await load();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => busyId = null);
  }

  List<Map> get shown {
    final needle = q.trim().toLowerCase();
    return orders.where((o) {
      if (filter != 'all' && _group('${o['status']}') != filter) return false;
      if (needle.isEmpty) return true;
      return '${o['number']}'.contains(needle) || '${o['customer_name'] ?? ''}'.toLowerCase().contains(needle) || '${o['customer_phone'] ?? ''}'.contains(needle);
    }).toList();
  }

  Map? get picked => sel == null ? null : orders.where((o) => o['id'] == sel).cast<Map?>().firstWhere((o) => o != null, orElse: () => null);

  @override
  Widget build(BuildContext context) {
    final rows = shown;
    final p = picked;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(34, 30, 34, 34),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Head(title: 'Orders', sub: 'Every order from your storefront, newest first', actions: [
          SizedBox(
            width: 260,
            height: 44,
            child: TextField(
              controller: search,
              onChanged: (v) => setState(() => q = v),
              decoration: InputDecoration(
                hintText: 'Search order, name or phone',
                hintStyle: const TextStyle(fontSize: 13, color: mut),
                prefixIcon: const Icon(Icons.search_rounded, size: 18, color: mut),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _cardLine)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _cardLine)),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 20),
        Row(children: [
          for (final f in const [('all', 'All'), ('new', 'Pending'), ('confirmed', 'Confirmed'), ('shipped', 'Shipped'), ('done', 'Delivered'), ('cancelled', 'Cancelled')])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => filter = f.$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: filter == f.$1 ? ink : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: filter == f.$1 ? ink : _cardLine),
                  ),
                  child: Text(f.$2, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: filter == f.$1 ? Colors.white : mut)),
                ),
              ),
            ),
          const Spacer(),
          Text('${rows.length} orders', style: const TextStyle(fontSize: 13, color: mut)),
        ]),
        const SizedBox(height: 16),
        if (loading)
          const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator(color: ink)))
        else if (err != null)
          Padding(padding: const EdgeInsets.symmetric(vertical: 40), child: Center(child: Text(err!, style: const TextStyle(color: mut))))
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Panel(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: Row(children: const [
                      SizedBox(width: 64, child: Text('ORDER', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                      Expanded(child: Text('CUSTOMER', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                      SizedBox(width: 74, child: Text('ITEMS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                      SizedBox(width: 96, child: Text('TOTAL', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                      SizedBox(width: 92, child: Text('METHOD', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                      SizedBox(width: 104, child: Text('STATUS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                      SizedBox(width: 96, child: Text('DATE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                    ]),
                  ),
                  const Divider(height: 1, color: _cardLine),
                  if (rows.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Text('No orders here yet.', style: TextStyle(color: mut)))
                  else
                    for (final o in rows)
                      InkWell(
                        onTap: () => setState(() => sel = '${o['id']}'),
                        child: Container(
                          decoration: BoxDecoration(color: sel == o['id'] ? _soft : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          child: Row(children: [
                            SizedBox(width: 64, child: Text('#${o['number']}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${o['customer_name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                                Text('${o['customer_phone'] ?? ''}', style: const TextStyle(fontSize: 12, color: mut)),
                              ]),
                            ),
                            SizedBox(width: 74, child: Text('${((o['items'] as List?) ?? const []).fold<int>(0, (a, i) => a + ((i as Map)['qty'] as num? ?? 0).toInt())}', style: const TextStyle(fontSize: 13, color: mut))),
                            SizedBox(width: 96, child: Text(inr((o['total_paise'] as num?) ?? 0), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
                            SizedBox(width: 92, child: Text('${o['method'] == 'delivery' ? 'Delivery' : o['method'] == 'pickup' ? 'Pickup' : 'Counter'}', style: const TextStyle(fontSize: 13, color: mut))),
                            SizedBox(width: 104, child: Align(alignment: Alignment.centerLeft, child: StatusPill('${o['status'] ?? ''}'))),
                            SizedBox(width: 96, child: Text(shortDate('${o['created_at'] ?? ''}'), style: const TextStyle(fontSize: 12.5, color: mut))),
                          ]),
                        ),
                      ),
                ]),
              ),
            ),
            if (p != null) ...[
              const SizedBox(width: 18),
              SizedBox(width: 360, child: _OrderDetail(order: p, busy: busyId == '${p['id']}', onStatus: (st) => setStatus(p, st), onClose: () => setState(() => sel = null))),
            ],
          ]),
      ]),
    );
  }
}

class _OrderDetail extends StatelessWidget {
  const _OrderDetail({required this.order, required this.busy, required this.onStatus, required this.onClose});
  final Map order;
  final bool busy;
  final ValueChanged<String> onStatus;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final items = ((o['items'] as List?) ?? const []).cast<Map>();
    final g = _group('${o['status'] ?? ''}');
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Order #${o['number']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          IconButton(onPressed: onClose, icon: const Icon(Icons.close_rounded, size: 18, color: mut), splashRadius: 18),
        ]),
        const SizedBox(height: 2),
        StatusPill('${o['status'] ?? ''}'),
        const SizedBox(height: 18),
        Text('${o['customer_name'] ?? ''}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text('${o['customer_phone'] ?? ''}', style: const TextStyle(fontSize: 13, color: mut)),
        if ('${o['address'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('${o['address']}', style: const TextStyle(fontSize: 13, color: mut, height: 1.4)),
        ],
        const SizedBox(height: 8),
        Text('${o['method'] == 'pickup' ? 'Pickup from shop' : 'Home delivery'}${'${o['zone_name'] ?? ''}'.isEmpty ? '' : ' · ${o['zone_name']}'}', style: const TextStyle(fontSize: 13, color: mut)),
        const SizedBox(height: 16),
        const Divider(height: 1, color: _cardLine),
        const SizedBox(height: 12),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(child: Text('${i['title'] ?? ''}', maxLines: 2, style: const TextStyle(fontSize: 13))),
              Text('×${i['qty'] ?? 1}', style: const TextStyle(fontSize: 13, color: mut)),
              const SizedBox(width: 12),
              Text(inr(((i['unit_price_paise'] as num?) ?? 0) * ((i['qty'] as num?) ?? 1)), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
          ),
        if (((o['delivery_fee_paise'] as num?) ?? 0) > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              const Expanded(child: Text('Delivery fee', style: TextStyle(fontSize: 13, color: mut))),
              Text(inr((o['delivery_fee_paise'] as num?) ?? 0), style: const TextStyle(fontSize: 13)),
            ]),
          ),
        const SizedBox(height: 10),
        const Divider(height: 1, color: _cardLine),
        const SizedBox(height: 12),
        Row(children: [
          const Expanded(child: Text('Total', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
          Text(inr((o['total_paise'] as num?) ?? 0), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 6),
        Text('Placed ${shortDate('${o['created_at'] ?? ''}')}', style: const TextStyle(fontSize: 12, color: mut)),
        const SizedBox(height: 18),
        if (busy)
          const Center(child: Padding(padding: EdgeInsets.all(8), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: ink))))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (g == 'new') _primary('Confirm order', () => onStatus('preparing')),
            if (g == 'confirmed') _primary('Mark shipped', () => onStatus('on_the_way')),
            if (g == 'shipped') _primary('Mark delivered', () => onStatus('delivered')),
            if (g != 'done' && g != 'cancelled')
              OutlinedButton(
                onPressed: () => onStatus('cancelled'),
                style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF8E0B21), side: const BorderSide(color: Color(0xFFF0C9CF)), minimumSize: const Size(0, 44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                child: const Text('Cancel'),
              ),
          ]),
        if ('${o['note'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _soft, borderRadius: BorderRadius.circular(10)),
            child: Text('Note: ${o['note']}', style: const TextStyle(fontSize: 12.5, color: mut)),
          ),
        ],
      ]),
    );
  }
}

class DeskProducts extends StatefulWidget {
  const DeskProducts(this.shop, {super.key});
  final Shop shop;
  @override
  State<DeskProducts> createState() => _DeskProductsState();
}

class _DeskProductsState extends State<DeskProducts> {
  List<Map> products = const [];
  List cats = const [];
  bool loading = true;
  String? err;
  String q = '';
  String cat = '';
  final search = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final s = widget.shop;
    try {
      final r = await Future.wait([
        s.api.call('GET', '${s.base}/lite/products'),
        s.api.call('GET', '${s.base}/lite/settings'),
      ]);
      if (!mounted) return;
      setState(() {
        products = (((r[0] as Map)['products'] as List?) ?? const []).cast<Map>();
        cats = ((r[1] as Map)['categories'] as List?) ?? const [];
        loading = false;
        err = null;
      });
    } catch (e) {
      if (mounted) setState(() { loading = false; err = errText(e); });
    }
  }

  Future<void> edit(Map? p) async {
    await showDialog<Object?>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: SizedBox(width: 560, height: 720, child: ClipRRect(borderRadius: BorderRadius.circular(18), child: ProductEdit(widget.shop, p))),
      ),
    );
    await load();
  }

  String catName(String? id) {
    for (final c in cats) {
      if ((c as Map)['id'] == id) return '${c['name']}';
    }
    return 'Uncategorised';
  }

  List<Map> get shown => products.where((p) {
        if (cat.isNotEmpty && p['category_id'] != cat) return false;
        final n = q.trim().toLowerCase();
        return n.isEmpty || '${p['title'] ?? ''}'.toLowerCase().contains(n);
      }).toList();

  @override
  Widget build(BuildContext context) {
    final rows = shown;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(34, 30, 34, 34),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Head(title: 'Products', sub: '${products.length} products in your shop', actions: [
          SizedBox(
            width: 240,
            height: 44,
            child: TextField(
              controller: search,
              onChanged: (v) => setState(() => q = v),
              decoration: InputDecoration(
                hintText: 'Search products',
                hintStyle: const TextStyle(fontSize: 13, color: mut),
                prefixIcon: const Icon(Icons.search_rounded, size: 18, color: mut),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _cardLine)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _cardLine)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          _primary('Add product', () => edit(null), icon: Icons.add_rounded),
        ]),
        const SizedBox(height: 20),
        Row(children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() => cat = ''),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: cat.isEmpty ? ink : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: cat.isEmpty ? ink : _cardLine)),
              child: Text('All', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cat.isEmpty ? Colors.white : mut)),
            ),
          ),
          const SizedBox(width: 8),
          for (final c in cats)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => cat = '${(c as Map)['id']}'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: cat == '${c['id']}' ? ink : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: cat == '${c['id']}' ? ink : _cardLine)),
                  child: Text('${c['name']}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cat == '${c['id']}' ? Colors.white : mut)),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        if (loading)
          const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator(color: ink)))
        else if (err != null)
          Padding(padding: const EdgeInsets.symmetric(vertical: 40), child: Center(child: Text(err!, style: const TextStyle(color: mut))))
        else
          Panel(
            padding: const EdgeInsets.all(8),
            child: Column(children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(children: [
                  Expanded(flex: 4, child: Text('PRODUCT', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                  Expanded(flex: 2, child: Text('PRICE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                  Expanded(flex: 2, child: Text('STOCK', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                  Expanded(flex: 2, child: Text('CATEGORY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                  SizedBox(width: 120, child: Text('STATUS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1, color: mut))),
                  SizedBox(width: 80, child: Text('', style: TextStyle(fontSize: 10.5))),
                ]),
              ),
              const Divider(height: 1, color: _cardLine),
              if (rows.isEmpty)
                const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Text('No products here yet.', style: TextStyle(color: mut)))
              else
                for (final p in rows)
                  InkWell(
                    onTap: () => edit(p),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      child: Row(children: [
                        Expanded(
                          flex: 4,
                          child: Row(children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(color: _soft, borderRadius: BorderRadius.circular(9), image: _imgOf(p) != null ? DecorationImage(image: NetworkImage(_imgOf(p)!), fit: BoxFit.cover) : null),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${p['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                                if ((p['image_count'] as num? ?? 0) > 1) Text('${p['image_count']} photos', style: const TextStyle(fontSize: 11.5, color: mut)),
                              ]),
                            ),
                          ]),
                        ),
                        Expanded(flex: 2, child: Text(inr((p['price_paise'] as num?) ?? 0), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
                        Expanded(flex: 2, child: Text(p['stock'] == null ? '—' : '${p['stock']}', style: const TextStyle(fontSize: 13, color: mut))),
                        Expanded(flex: 2, child: Text(catName(p['category_id'] as String?), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: mut))),
                        SizedBox(
                          width: 120,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              p['sold_out'] == true ? 'Sold out' : 'Live',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p['sold_out'] == true ? const Color(0xFF8E0B21) : const Color(0xFF046B51)),
                            ),
                          ),
                        ),
                        SizedBox(width: 80, child: Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => edit(p), child: const Text('Edit', style: TextStyle(fontSize: 12.5, color: ink, fontWeight: FontWeight.w700))))),
                      ]),
                    ),
                  ),
            ]),
          ),
      ]),
    );
  }
}

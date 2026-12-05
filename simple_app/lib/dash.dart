import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'theme.dart';

/// Sales card: dark, one big number, a 7-day bar chart.
class SalesCard extends StatefulWidget {
  const SalesCard(this.d, {super.key});
  final Map d;
  @override
  State<SalesCard> createState() => _SalesCardState();
}

class _SalesCardState extends State<SalesCard> {
  bool week = false;
  @override
  Widget build(BuildContext context) {
    final cur = (widget.d[week ? 'week' : 'today'] as Map?) ?? {};
    final trend = [for (final x in (widget.d['trend'] as List? ?? [])) (x as Map)];
    final mx = trend.fold<int>(1, (m, x) => ((x['n'] as num?)?.toInt() ?? 0) > m ? (x['n'] as num).toInt() : m);
    const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    String dayName(String s) { final p = DateTime.tryParse(s); return p == null ? '' : wd[p.weekday - 1]; }
    Widget chip(String l, bool on) => GestureDetector(
          onTap: () => setState(() => week = l == '7 days'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(color: on ? lime : Colors.white12, borderRadius: BorderRadius.circular(20)),
            child: Text(l, style: TextStyle(color: on ? ink : Colors.white70, fontWeight: FontWeight.w700, fontSize: 14)),
          ),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(26)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('SALES', style: TextStyle(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1.4))),
          chip('Today', !week), const SizedBox(width: 8), chip('7 days', week),
        ]),
        const SizedBox(height: 10),
        Text(rupees((cur['total_paise'] as num?) ?? 0), style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: -1)),
        const SizedBox(height: 2),
        Text('${cur['orders'] ?? 0} ${((cur['orders'] ?? 0) == 1) ? 'order' : 'orders'}', style: const TextStyle(color: Colors.white70, fontSize: 16)),
        if (trend.isNotEmpty) ...[
          const SizedBox(height: 18),
          SizedBox(height: 96, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < trend.length; i++) Expanded(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Container(height: 6 + 40.0 * (((trend[i]['n'] as num?) ?? 0) / mx), decoration: BoxDecoration(color: i == trend.length - 1 ? lime : Colors.white24, borderRadius: BorderRadius.circular(6))),
                const SizedBox(height: 6),
                Text(dayName('${trend[i]['day']}'), style: const TextStyle(color: Colors.white54, fontSize: 11)),
              ]),
            )),
          ])),
        ],
      ]),
    );
  }
}

/// A row that needs the owner: icon, text, arrow.
class ActionRow extends StatelessWidget {
  const ActionRow(this.icon, this.title, this.sub, this.onTap, {super.key});
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card1(
        onTap: onTap,
        pad: 14,
        child: Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: lime, borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: ink)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text(sub, style: const TextStyle(fontSize: 14, color: mut)),
          ])),
          const Icon(Icons.chevron_right, color: mut),
        ]),
      );
}

/// Three round shortcuts.
class QuickActions extends StatelessWidget {
  const QuickActions(this.items, {super.key});
  final List<(IconData, String, VoidCallback)> items;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: line)),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: items[i].$3,
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Column(children: [
                  Container(width: 46, height: 46, decoration: const BoxDecoration(color: lime, shape: BoxShape.circle), child: Icon(items[i].$1, color: ink)),
                  const SizedBox(height: 8),
                  Text(items[i].$2, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                ])),
              ),
            )),
          ],
        ]),
      );
}

/// Best sellers: ranked cards you swipe sideways, with the product photo.
class TopSellers extends StatelessWidget {
  const TopSellers(this.top, this.prods, {super.key});
  final List top, prods;
  @override
  Widget build(BuildContext context) {
    final l = top.take(5).toList();
    if (l.isEmpty) return const SizedBox.shrink();
    String? thumb(String title) {
      for (final p in prods) { if ((p as Map)['title'] == title && p['thumb_url'] != null) return '${p['thumb_url']}'; }
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.fromLTRB(4, 4, 4, 10), child: Text('Best sellers', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
        SizedBox(
          height: 206,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: l.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final x = l[i] as Map;
              final title = '${x['title']}';
              final img = thumb(title);
              return Container(
                width: 148,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: line)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Stack(children: [
                    Container(
                      width: 132, height: 112,
                      decoration: BoxDecoration(color: i == 0 ? lime : const Color(0xFFF1EFE8), borderRadius: BorderRadius.circular(16)),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: img != null
                          ? Image.network(img, width: 132, height: 112, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.checkroom, size: 34, color: mut))
                          : Text(title.characters.first.toUpperCase(), style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800, color: ink)),
                    ),
                    Positioned(left: 8, top: 8, child: Container(
                      width: 28, height: 28,
                      decoration: BoxDecoration(color: i == 0 ? ink : Colors.white, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Text('${i + 1}', style: TextStyle(color: i == 0 ? Colors.white : ink, fontWeight: FontWeight.w800, fontSize: 14)),
                    )),
                  ]),
                  const SizedBox(height: 10),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                  const SizedBox(height: 2),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('${x['qty']} sold', style: const TextStyle(fontSize: 14, color: mut, fontWeight: FontWeight.w600))),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}


/// Bell: orders waiting for the owner. Each row opens that order.
void showAlerts(BuildContext context, List recent, void Function(String id) openOrder) {
  final fresh = [for (final o in recent) if ((o as Map)['status'] == 'new') o];
  showModalBottomSheet(
    context: context,
    backgroundColor: bg,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (c) => SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('New orders', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (fresh.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Text('No new orders. They show up here.', style: TextStyle(color: mut, fontSize: 16)))
        else for (final o in fresh) InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () { Navigator.pop(c); openOrder('${o['id']}'); },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Container(width: 10, height: 10, decoration: const BoxDecoration(color: wagreen, shape: BoxShape.circle)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Order #${o['number']} from ${o['customer_name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${rupees((o['total_paise'] as num?) ?? 0)}  |  Tap to confirm', style: const TextStyle(fontSize: 14, color: mut)),
              ])),
              const Icon(Icons.chevron_right, color: mut),
            ]),
          ),
        ),
      ]),
    )),
  );
}

/// "Action needed": a to-do list of what the owner should do next. Hidden when empty.
class ActionList extends StatelessWidget {
  const ActionList(this.items, {super.key});
  final List<(IconData, String, String, VoidCallback)> items;
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 10), child: Row(children: [
          const Text('Action needed', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(width: 10),
          Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2), decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(12)), child: Text('${items.length}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700))),
        ])),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: line)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: line, indent: 74),
              InkWell(
                onTap: items[i].$4,
                child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
                  Container(width: 44, height: 44, decoration: BoxDecoration(color: lime, borderRadius: BorderRadius.circular(14)), child: Icon(items[i].$1, color: ink)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(items[i].$2, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(items[i].$3, style: const TextStyle(fontSize: 14, color: mut)),
                  ])),
                  const Icon(Icons.chevron_right, color: mut),
                ])),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'controls.dart';
import 'theme.dart';

/// Sales card: dark, one big number, a bar chart. Today, 7 days or a custom date range.
class SalesCard extends StatefulWidget {
  const SalesCard(this.fetch, {super.key, this.pickRange, this.refresh});
  /// Reload when this fires (the app's refresh tick or a push).
  final Listenable? refresh;
  /// Returns {total_paise, orders, trend:[{day,n,total_paise}]} for the days from..to (yyyy-mm-dd).
  final Future<Map> Function(String from, String to) fetch;
  /// Test hook: replaces the calendar sheet.
  final Future<DateTimeRange?> Function(BuildContext)? pickRange;
  @override
  State<SalesCard> createState() => _SalesCardState();
}

String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
/// Growth of [cur] over [prev] in whole percent. Null when there is nothing to compare with (prev is 0).
int? growthPct(num cur, num prev) => prev > 0 ? ((cur - prev) * 100 / prev).round() : null;

/// The period right before from..to, with the same number of days (yyyy-mm-dd both ends).
(String, String) previousRange(DateTime from, DateTime to) {
  final n = to.difference(from).inDays + 1;
  return (_ymd(from.subtract(Duration(days: n))), _ymd(from.subtract(const Duration(days: 1))));
}

String _dm(DateTime d) => '${d.day} ${_mon[d.month - 1]}';

class _SalesCardState extends State<SalesCard> {
  String mode = 'today';
  DateTimeRange? custom;
  Map? data;
  num? prevTotal; // sales of the period before this one; null while unknown or when it could not be loaded
  bool failed = false;
  int _seq = 0; // only the newest request may fill the card (quick taps on Today / 7 days / Custom)

  @override
  void initState() { super.initState(); load(); widget.refresh?.addListener(load); }
  @override
  void dispose() { widget.refresh?.removeListener(load); super.dispose(); }

  DateTime get _today { final n = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30)); return DateTime(n.year, n.month, n.day); }

  Future<void> load() async {
    final t0 = _today;
    final DateTime from, to;
    if (mode == 'custom' && custom != null) { from = custom!.start; to = custom!.end; }
    else if (mode == '7d') { from = t0.subtract(const Duration(days: 6)); to = t0; }
    else { from = t0.subtract(const Duration(days: 6)); to = t0; }
    final my = ++_seq;
    try {
      final d = await widget.fetch(_ymd(from), _ymd(to));
      if (mounted && my == _seq) setState(() { data = d; failed = false; });
    } catch (_) {
      if (mounted && my == _seq) setState(() => failed = true);
      return;
    }
    // Growth needs the period before. Today uses yesterday from the same answer; 7 days and custom ask for the previous equal range.
    if (mode == 'today') {
      if (mounted && my == _seq) setState(() => prevTotal = null);
      return;
    }
    try {
      final r = previousRange(from, to);
      final d = await widget.fetch(r.$1, r.$2);
      final tot = (d['total_paise'] as num?) ?? ((d['trend'] as List? ?? []).fold<num>(0, (m, x) => m + (((x as Map)['total_paise'] as num?) ?? 0)));
      if (mounted && my == _seq) setState(() => prevTotal = tot);
    } catch (_) {
      if (mounted && my == _seq) setState(() => prevTotal = null);
    }
  }

  Future<void> pickCustom() async {
    final t0 = _today;
    final r = widget.pickRange != null
        ? await widget.pickRange!(context)
        : await showDateRangePicker(
            context: context,
            firstDate: t0.subtract(const Duration(days: 365)), // the server answers up to 366 days
            lastDate: t0,
            initialDateRange: custom ?? DateTimeRange(start: t0.subtract(const Duration(days: 6)), end: t0),
            helpText: 'Pick dates',
            saveText: 'Apply',
            builder: (c, w) => Theme(
              data: Theme.of(c).copyWith(
                colorScheme: ColorScheme.fromSeed(seedColor: acc, brightness: Brightness.light).copyWith(primary: ink, onPrimary: Colors.white, surface: bg, secondaryContainer: acc, onSecondaryContainer: Colors.white),
                datePickerTheme: DatePickerThemeData(
                  backgroundColor: bg,
                  rangeSelectionBackgroundColor: const Color(0xFFF1F1F1),
                  rangePickerBackgroundColor: bg,
                  headerBackgroundColor: ink,
                  headerForegroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
              child: w!,
            ),
          );
    if (r == null || !mounted) return;
    setState(() { custom = r; mode = 'custom'; data = null; prevTotal = null; });
    load();
  }

  @override
  Widget build(BuildContext context) {
    // On a short phone the numbers stay, but the card gives back height so the seller's
    // next action still lands above the fold.
    final compact = MediaQuery.of(context).size.height < 700;
    final trend = [for (final x in (data?['trend'] as List? ?? [])) (x as Map)];
    final shown = mode == 'today' ? trend.skip(trend.length > 1 ? trend.length - 1 : 0).toList() : trend;
    final total = shown.fold<num>(0, (m, x) => m + ((x['total_paise'] as num?) ?? 0));
    final orders = shown.fold<int>(0, (m, x) => m + ((x['n'] as num?)?.toInt() ?? 0));
    // The chart plots exactly the series the headline sums. Drawing the whole week under a
    // "Today" headline is what let a card read "Rs 0" with two bars worth 4240 and 4650 above
    // it: the number and the bars came from different slices of the answer.
    final plotted = shown;
    final per = (plotted.length / 14).ceil().clamp(1, 1000);
    final bars = <(String, num)>[];
    for (var i = 0; i < plotted.length; i += per) {
      final grp = plotted.sublist(i, (i + per).clamp(0, plotted.length));
      final p = DateTime.tryParse('${grp.first['day']}');
      final label = p == null ? '' : (per == 1 ? (plotted.length <= 7 ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][p.weekday - 1] : '${p.day}') : _dm(p));
      bars.add((label, grp.fold<num>(0, (m, x) => m + ((x['total_paise'] as num?) ?? 0))));
    }
    int? growth;
    if (data != null) {
      if (mode == 'today') {
        if (trend.length >= 2) growth = growthPct(total, (trend[trend.length - 2]['total_paise'] as num?) ?? 0);
      } else if (prevTotal != null) {
        growth = growthPct(total, prevTotal!);
      }
    }
    final mx = bars.fold<num>(1, (m, x) => x.$2 > m ? x.$2 : m);
    Widget chip(String key, String l) {
      final on = mode == key;
      // The pill stays 34 high and stays exactly where it was drawn; the touch area grows to 44
      // by taking the 10 px of empty space below it (the gap under the row gives it back, so the
      // card's height and every figure under it are unchanged).
      return Pressable(
        radius: 20,
        onDark: true,
        onTap: () { if (key == 'custom') { pickCustom(); } else { setState(() { mode = key; data = null; prevTotal = null; }); load(); } },
        child: SizedBox(
          height: 44,
          child: Align(
            alignment: Alignment.topCenter,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(color: on ? Colors.white : const Color(0x24FFFFFF), borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (key == 'custom') Padding(padding: const EdgeInsets.only(right: 5), child: Icon(Icons.calendar_month_outlined, size: 16, color: on ? ink : Colors.white)),
                Text(l, style: TextStyle(color: on ? ink : Colors.white, fontWeight: FontWeight.w700, fontSize: Tx.body)),
              ]),
            ),
          ),
        ),
      );
    }
    final sub = mode == 'custom' && custom != null ? '${_dm(custom!.start)} - ${_dm(custom!.end)}' : (mode == '7d' ? 'Last 7 days' : 'Today');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(compact ? 16 : 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2E2E2B), Color(0xFF141413)]),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0x1AFFFFFF)),
        boxShadow: const [BoxShadow(color: Color(0x1F0D0D0D), blurRadius: 2, offset: Offset(0, 1)), BoxShadow(color: Color(0x4D0D0D0D), blurRadius: 36, offset: Offset(0, 18), spreadRadius: -12)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('SALES', style: TxStyles.overline.copyWith(color: Colors.white70)),
        const SizedBox(height: 12),
        // One row, always. A Wrap turned the three chips into three stacked lines at 1.2 text scale
        // on a 360 screen, which reads as a broken card rather than a row of choices. They stay in a
        // row, centred while they fit, and scroll sideways when they do not (like the Orders strip).
        LayoutBuilder(builder: (ctx, c) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              chip('today', 'Today'),
              const SizedBox(width: 8),
              chip('7d', '7 days'),
              const SizedBox(width: 8),
              chip('custom', 'Custom'),
            ]),
          ),
        )),
        // 6, not 16: the chips' 44 dp touch boxes took the 10 px back, so the card is the same height.
        const SizedBox(height: 6),
        SizedBox(height: 48.2, child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Flexible(
            child: data == null
                // A bar the size of the number while it loads, so the figure does not pop in from a dot.
                ? (failed
                    ? const Text('—', style: TextStyle(color: Colors.white, fontSize: Tx.display, fontWeight: FontWeight.w700, height: 1.05))
                    : Container(width: 138, height: 34, decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(8))))
                : FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(rupees(total), style: const TextStyle(color: Colors.white, fontSize: Tx.display, fontWeight: FontWeight.w700, letterSpacing: 0, height: 1.05, fontFeatures: [FontFeature.tabularFigures()]))),
          ),
          if (growth != null) ...[
            const SizedBox(width: 10),
            Container(
              key: const Key('growth_chip'),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(growth >= 0 ? Icons.trending_up_outlined : Icons.trending_down_outlined, size: 15, color: Colors.white),
                const SizedBox(width: 3),
                Text('${growth >= 0 ? '+' : ''}$growth%', style: TxStyles.cap.copyWith(color: Colors.white)),
              ]),
            ),
          ],
        ])),
        if (failed)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: GestureDetector(
              onTap: () { HapticFeedback.lightImpact(); load(); },
              behavior: HitTestBehavior.opaque,
              child: const Text('Could not load sales. Tap to retry.', style: TextStyle(color: Colors.white70, fontSize: Tx.cap, decoration: TextDecoration.underline)),
            ),
          ),
        const SizedBox(height: 2),
        if (data == null && !failed)
          // A bar where the order count goes: 0 must only ever mean a real zero, never "not loaded
          // yet". The same line of text sits invisibly behind it, so the bar is exactly as tall as
          // the real line at any text size and the card cannot jump 6 px when the answer lands.
          Stack(alignment: Alignment.centerLeft, children: [
            Text('$sub  |  0 orders', style: const TextStyle(color: Colors.transparent, fontSize: Tx.body, fontWeight: FontWeight.w500)),
            Container(width: 122, height: 14, decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(6))),
          ])
        else
          Text('$sub  |  $orders ${orders == 1 ? 'order' : 'orders'}', style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: Tx.body, fontWeight: FontWeight.w500)),
        if (bars.isEmpty) ...[
          // Same height as the real chart: picking Today / 7 days / Custom never makes the card (and the page under it) jump while the numbers load.
          const SizedBox(height: 16),
          SizedBox(height: compact ? 56 : 84, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 7; i++) Expanded(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Container(height: 6, decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(4))),
                const SizedBox(height: 4),
                const Text('', maxLines: 1, style: TextStyle(fontSize: Tx.cap)),
              ]),
            )),
          ])),
        ],
        if (bars.isNotEmpty) ...[
          const SizedBox(height: 16),
          SizedBox(height: compact ? 56 : 84, child: LayoutBuilder(builder: (ctx, cons) {
            // A label cut to "6 D" or "12" is worse than a shorter label: the line above the chart
            // already names the months. So each label is measured against the column it will get.
            final labels = axisLabels(ctx, cons.maxWidth, [for (final b in bars) b.$1]);
            return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < bars.length; i++) Expanded(child: Padding(
              padding: EdgeInsets.symmetric(horizontal: bars.length > 10 ? 2 : 4),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                // The number above the bar: a chart you can read without tapping.
                if (bars[i].$2 > 0) ...[
                  // Rupees, like the headline above it. Printing the raw paise made a Rs 42.40 day
                  // read "4240" next to a headline of "Rs 0", and the narrow column then clipped
                  // even that. FittedBox shrinks a long figure instead of cutting it in half.
                  FittedBox(fit: BoxFit.scaleDown, child: Text(rupees(bars[i].$2).replaceFirst('Rs ', ''), maxLines: 1, softWrap: false, style: TextStyle(color: (mode == 'today' || mode == '7d') && i == bars.length - 1 ? Colors.white : Colors.white70, fontSize: Tx.micro, fontWeight: FontWeight.w600, height: 1.1))),
                  const SizedBox(height: 4),
                ] else
                  const SizedBox(height: 16),
                // One or two days only: a bar that fills the whole card reads as a broken chart, not as
                // a day's sales. Cap it and centre it, so Today looks like one column the way it should.
                Center(child: Container(width: bars.length <= 2 ? 56 : null, height: 6 + (compact ? 15.0 : 30.0) * (bars[i].$2 / mx), decoration: BoxDecoration(color: (mode == 'today' || mode == '7d') ? (i == bars.length - 1 ? Colors.white : Colors.white24) : Colors.white.withValues(alpha: bars[i].$2 > 0 ? 1 : 0.35), borderRadius: BorderRadius.circular(6)))),
                const SizedBox(height: 4),
                Text(labels[i], maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: const TextStyle(color: Colors.white70, fontSize: Tx.micro, height: 1.2)),
              ]),
            )),
            ]);
          })),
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
          Container(width: 46, height: 46, decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A3A37), Color(0xFF141413)]), borderRadius: BorderRadius.circular(15)), child: Icon(icon, color: Colors.white, size: 22)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TxStyles.h3),
            Text(sub, style: const TextStyle(fontSize: Tx.body, color: mut)),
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
            // Same card radius and same badge shape as the action rows above, so the page has one
            // shape language: 20 for cards, 15 for the dark icon badge.
            Expanded(child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(kRadiusCard), boxShadow: const [BoxShadow(color: Color(0x0F0D0D0D), blurRadius: 2, offset: Offset(0, 1)), BoxShadow(color: Color(0x140D0D0D), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8)]), child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadiusCard), side: const BorderSide(color: Color(0x0D0D0D0D))),
              child: InkWell(
                borderRadius: BorderRadius.circular(kRadiusCard),
                onTap: items[i].$3,
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Column(children: [
                  Container(width: 46, height: 46, decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(15)), child: Icon(items[i].$1, color: Colors.white)),
                  const SizedBox(height: 8),
                  Text(items[i].$2, style: const TextStyle(fontSize: Tx.body, fontWeight: FontWeight.w700)),
                ])),
              ),
            ))),
          ],
        ]),
      );
}

/// Best sellers: ranked cards you swipe sideways, with the product photo.
class TopSellers extends StatelessWidget {
  const TopSellers(this.top, this.prods, {super.key, this.orders = 0});
  final List top, prods;
  /// Orders that count as sales so far. The section shows from 8 on.
  final int orders;
  @override
  Widget build(BuildContext context) {
    final l = [for (final x in top) if (((x as Map)['qty'] as num? ?? 0) >= 1) x].take(6).toList();
    if (orders < 8 || l.isEmpty) return const SizedBox.shrink();
    String? thumb(String title) {
      for (final p in prods) { if ((p as Map)['title'] == title && p['thumb_url'] != null) return '${p['thumb_url']}'; }
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.fromLTRB(4, 4, 4, 10), child: Text('Best sellers', style: TextStyle(fontSize: Tx.h2, fontWeight: FontWeight.w700))),
        SizedBox(
          height: 206,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: l.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final x = l[i];
              final title = '${x['title']}';
              final img = thumb(title);
              return Container(
                width: 148,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0x0D0D0D0D)), boxShadow: const [BoxShadow(color: Color(0x0F0D0D0D), blurRadius: 2, offset: Offset(0, 1)), BoxShadow(color: Color(0x140D0D0D), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8)]),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Stack(children: [
                    Container(
                      width: 132, height: 112,
                      decoration: BoxDecoration(color: i == 0 ? brand : const Color(0xFFF1F1F1), borderRadius: BorderRadius.circular(12)),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: img != null
                          ? Image.network(filterQuality: FilterQuality.high, frameBuilder: fadeFrame, gaplessPlayback: true, img, cacheWidth: 480, width: 132, height: 112, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.checkroom, size: 34, color: mut))
                          : Text(title.characters.first.toUpperCase(), style: const TextStyle(fontSize: Tx.display, fontWeight: FontWeight.w700, color: ink)),
                    ),
                    Positioned(left: 8, top: 8, child: Container(
                      width: 28, height: 28,
                      decoration: BoxDecoration(color: i == 0 ? ink : Colors.white, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Text('${i + 1}', style: TextStyle(color: i == 0 ? Colors.white : ink, fontWeight: FontWeight.w700, fontSize: Tx.body)),
                    )),
                  ]),
                  const SizedBox(height: 12),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: Tx.body, fontWeight: FontWeight.w700))),
                  const SizedBox(height: 2),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('${x['qty']} sold', style: const TextStyle(fontSize: Tx.body, color: mut, fontWeight: FontWeight.w600))),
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
///
/// An overlay entry, not a modal route, on purpose. A route ignores taps for as long as its
/// entrance animation runs, so a thumb faster than the slide-up does nothing at all: measured in
/// the harness, taps on a row during the slide landed 0 times out of 3, and 3 out of 3 once it
/// settled. The sheet still slides, but it takes taps from its first frame.
void showAlerts(BuildContext context, List recent, void Function(String id) openOrder) {
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  var closed = false;
  void close() {
    if (closed) return;
    closed = true;
    entry.remove();
  }
  entry = OverlayEntry(builder: (_) => _AlertsSheet(recent: recent, onOpen: (id) { close(); openOrder(id); }, onClose: close));
  overlay.insert(entry);
}

class _AlertsSheet extends StatefulWidget {
  const _AlertsSheet({required this.recent, required this.onOpen, required this.onClose});
  final List recent;
  final void Function(String id) onOpen;
  final VoidCallback onClose;
  @override
  State<_AlertsSheet> createState() => _AlertsSheetState();
}

class _AlertsSheetState extends State<_AlertsSheet> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))..forward();
  @override
  void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(child: GestureDetector(key: const Key('alerts_barrier'), behavior: HitTestBehavior.opaque, onTap: widget.onClose, child: const ColoredBox(color: Color(0x33000000)))),
        Align(
          alignment: Alignment.bottomCenter,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: c, curve: Curves.easeOutCubic)),
            child: Material(
              key: const Key('alerts_sheet'),
              color: bg,
              clipBehavior: Clip.antiAlias,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: SafeArea(child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Notifications', style: TextStyle(fontSize: Tx.h1, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  if (widget.recent.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Text('Nothing yet. New and confirmed orders show up here.', style: TextStyle(color: mut, fontSize: Tx.h3)))
                  else
                    for (final o in widget.recent) InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => widget.onOpen('${o['id']}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(children: [
                          Container(width: 34, height: 34, decoration: BoxDecoration(color: o['status'] == 'new' ? brand : const Color(0xFFCDFEE1), shape: BoxShape.circle), child: Icon(o['status'] == 'new' ? Icons.shopping_bag_outlined : Icons.check_outlined, size: 19, color: o['status'] == 'new' ? Colors.white : wagreen)),
                          const SizedBox(width: 12),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(o['status'] == 'new' ? 'Order #${o['number']} from ${o['customer_name']}' : '${o['customer_name']} confirmed order #${o['number']}', style: const TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text('${rupees((o['total_paise'] as num?) ?? 0)}  |  ${o['status'] == 'new' ? 'Tap to confirm' : 'Ready to ship'}', style: const TextStyle(fontSize: Tx.body, color: mut)),
                          ])),
                          const Icon(Icons.chevron_right, color: mut),
                        ]),
                      ),
                    ),
                ]),
              )),
            ),
          ),
        ),
      ]);
}

/// "Action needed": a to-do list of what the owner should do next. Hidden when empty.
class ActionList extends StatelessWidget {
  const ActionList(this.items, {super.key, this.extra, this.extraCount = 0});
  final List<(IconData, String, String, VoidCallback)> items;
  /// Extra section inside the same card (the stock rows); extraCount adds to the badge.
  final Widget? extra;
  final int extraCount;
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty && extra == null) return const SizedBox.shrink();
    // The first item is the one thing this screen wants done, so it is the only filled control
    // above the fold. Everything else stays a light row underneath it.
    final lead = items.isNotEmpty ? items.first : null;
    final rest = items.length > 1 ? items.sublist(1) : const <(IconData, String, String, VoidCallback)>[];
    Widget row((IconData, String, String, VoidCallback) it) => InkWell(
          onTap: it.$4,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(width: 46, height: 46, decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(15)), child: Icon(it.$1, color: Colors.white, size: 22)),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it.$2, style: TxStyles.h3),
                Text(it.$3, style: const TextStyle(fontSize: Tx.body, color: mut, height: 1.5)),
              ])),
              const Icon(Icons.chevron_right, color: mut),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
          child: Row(children: [
            Text('Action needed', style: TxStyles.h2),
            const SizedBox(width: 10),
            Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2), decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(8)), child: Text('${items.length + extraCount}', style: const TextStyle(color: Colors.white, fontSize: Tx.cap, fontWeight: FontWeight.w600))),
          ]),
        ),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadiusCard), side: const BorderSide(color: line)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            if (lead != null)
              Material(
                color: ink,
                child: InkWell(
                  onTap: lead.$4,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 14, 18),
                    child: Row(children: [
                      Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(15)), child: Icon(lead.$1, color: Colors.white, size: 22)),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(lead.$2, style: const TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w600, color: Colors.white, height: 1.35)),
                        const SizedBox(height: 2),
                        Text(lead.$3, style: const TextStyle(fontSize: Tx.body, color: Color(0xB3FFFFFF), height: 1.5)),
                      ])),
                      const SizedBox(width: 8),
                      Container(width: 34, height: 34, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.arrow_forward, size: 18, color: ink)),
                    ]),
                  ),
                ),
              ),
            for (var i = 0; i < rest.length; i++) ...[
              const Divider(height: 1, color: line, indent: 74),
              row(rest[i]),
            ],
            if (extra != null) ...[
              if (items.isNotEmpty) const Divider(height: 1, color: line, indent: 74),
              extra!,
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Date labels the chart can actually show: the whole label where it fits, the day alone where the
/// column is narrow, and every other day where even that does not fit. A clipped label ("6 D") reads
/// as a bug, and it never trips an overflow check, so the width is measured here instead.
List<String> axisLabels(BuildContext ctx, double width, List<String> raw) {
  final scaler = MediaQuery.textScalerOf(ctx);
  double need(String s) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: const TextStyle(fontSize: Tx.micro, height: 1.2)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final w = tp.width;
    tp.dispose();
    return w;
  }

  final col = width / raw.length;
  final room = col - 2; // the column padding, both sides
  if (raw.every((s) => need(s) <= room)) return raw;
  final day = [for (final s in raw) s.contains(' ') ? s.substring(0, s.indexOf(' ')) : s];
  if (day.every((s) => need(s) <= room)) return day;
  for (final every in [2, 3]) {
    final out = List<String>.generate(raw.length, (i) => i % every == 0 ? day[i] : '');
    if (out.every((s) => s.isEmpty || need(s) <= room)) return out;
  }
  return List<String>.generate(raw.length, (i) => i % 4 == 0 ? day[i] : '');
}

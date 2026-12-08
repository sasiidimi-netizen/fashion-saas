import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'home.dart';
import 'i18n.dart';
import 'products.dart';
import 'theme.dart';

/// Low stock means this many or fewer left (but at least 1). Applies per size for
/// size-tracked products, to the total for the rest.
const lowStockMax = 2;

const _sizeOrder = ['S', 'M', 'L', 'XL', 'XXL', 'Free'];

/// One product's stock problem, computed from the product list payload.
class StockIssue {
  StockIssue(this.p, this.kind, this.outSizes, this.lowSizes);

  final Map p;

  /// 'out': nothing left to sell (or marked Sold out by hand).
  /// 'partial': some tracked sizes at 0, others in stock.
  /// 'low': nothing at 0, but at least one count is 1..lowStockMax.
  final String kind;

  /// Tracked sizes with 0 left, in the product's size order. Empty for single-stock products.
  final List<String> outSizes;

  /// Tracked sizes with 1..lowStockMax left, in the product's size order.
  final Map<String, int> lowSizes;

  bool get sizeTracked => p['size_stock'] is Map;
  String get id => '${p['id']}';
  String get title => '${p['title']}';
}

/// Sizes in the order the product form shows them: the known list first, custom sizes after.
List<String> sizeOrderOf(Map p) {
  final opts = [for (final o in (p['options'] as List? ?? const [])) '$o'];
  return [
    for (final sz in _sizeOrder)
      if (opts.contains(sz)) sz,
    for (final sz in opts)
      if (!_sizeOrder.contains(sz)) sz,
  ];
}

/// Groups the product list into stock issues: fully sold out first, then partial size
/// stockouts, then low stock. Products with no problem are left out. A size that was
/// never tracked (in options but not in size_stock) is never treated as sold out.
List<StockIssue> stockIssues(List prods) {
  final out = <StockIssue>[];
  for (final p0 in prods) {
    final p = p0 as Map;
    final ss = p['size_stock'];
    if (ss is Map) {
      num? n(String s) => ss[s] as num?;
      final order = sizeOrderOf(p);
      final outS = [for (final s in order) if (n(s) == 0) s];
      final lowS = {
        for (final s in order)
          if ((n(s) ?? 0) >= 1 && (n(s) ?? 0) <= lowStockMax) s: (n(s)!).toInt(),
      };
      if (p['sold_out'] == true) {
        out.add(StockIssue(p, 'out', outS, lowS));
      } else if (outS.isNotEmpty) {
        out.add(StockIssue(p, 'partial', outS, lowS));
      } else if (lowS.isNotEmpty) {
        out.add(StockIssue(p, 'low', const [], lowS));
      }
    } else {
      if (p['sold_out'] == true) {
        out.add(StockIssue(p, 'out', const [], const {}));
      } else {
        final st = p['stock'] as num?;
        if (st != null && st >= 1 && st <= lowStockMax) {
          out.add(StockIssue(p, 'low', const [], const {}));
        }
      }
    }
  }
  const rank = {'out': 0, 'partial': 1, 'low': 2};
  out.sort((a, b) => rank[a.kind]!.compareTo(rank[b.kind]!));
  return out;
}

/// Stock rows shared by Home ("Action needed") and the Products stock filter.
/// Every change is instant on screen; the PATCH runs behind it and a failure
/// rolls back by reloading from the server with a toast.
class StockRows extends StatefulWidget {
  const StockRows({
    super.key,
    required this.shop,
    required this.issues,
    required this.onSaved,
    this.onOpen,
  });

  final Shop shop;
  final List<StockIssue> issues;

  /// Called after a save lands (or fails): the parent reloads quietly so rows
  /// that are fixed disappear and counts come back from the server.
  final Future<void> Function() onSaved;

  /// Tapping the product photo or title opens the full editor.
  final void Function(Map product)? onOpen;

  @override
  State<StockRows> createState() => _StockRowsState();
}

class _StockRowsState extends State<StockRows> {
  /// Chips with their stepper open, keyed 'productId|size' ('productId|' for single stock).
  final Set<String> openStepper = {};
  final Map<String, Timer> debounce = {};

  @override
  void dispose() {
    for (final t in debounce.values) {
      t.cancel();
    }
    super.dispose();
  }

  void queueSave(Map p) {
    debounce['${p['id']}']?.cancel();
    debounce['${p['id']}'] = Timer(
      const Duration(milliseconds: 600),
      () => save(p),
    );
  }

  Future<void> save(Map p) async {
    final Object body = p['size_stock'] is Map
        ? {
            'size_stock': {
              for (final e in (p['size_stock'] as Map).entries)
                '${e.key}': (e.value as num).toInt(),
            },
          }
        : {
            'stock': (p['stock'] as num?)?.toInt(),
            'sold_out': p['sold_out'] == true,
          };
    try {
      await widget.shop.api.call(
        'PATCH',
        '${widget.shop.base}/lite/products/${p['id']}',
        body,
      );
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) await widget.onSaved();
  }

  void step(Map p, String? size, int d) {
    HapticFeedback.selectionClick();
    setState(() {
      if (size != null) {
        final ss = Map<String, dynamic>.from(p['size_stock'] as Map);
        ss[size] = (((ss[size] as num?) ?? 0) + d).clamp(0, 100000);
        p['size_stock'] = ss;
        final total = ss.values.fold<num>(0, (a, b) => a + (b as num));
        p['stock'] = total;
        if (total > 0) p['sold_out'] = false;
      } else {
        final v = (((p['stock'] as num?) ?? 0) + d).clamp(0, 100000);
        p['stock'] = v;
        p['sold_out'] = v == 0;
      }
    });
    queueSave(p);
  }

  Future<void> restockSheet(StockIssue issue) async {
    HapticFeedback.selectionClick();
    final p = issue.p;
    final order = sizeOrderOf(p);
    if (order.isEmpty) return;
    final ss = (p['size_stock'] as Map?) ?? const {};
    final initial = {for (final sz in order) sz: (ss[sz] as num? ?? 0).toInt()};
    final saved = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (c) => SizeStockSheet(
        order: order,
        initial: initial,
        canSingle: p['size_stock'] is Map,
      ),
    );
    if (!mounted) return;
    if (saved is Map<String, int>) {
      setState(() {
        p['size_stock'] = Map<String, dynamic>.from(saved);
        final total = saved.values.fold<num>(0, (a, b) => a + b);
        p['stock'] = total;
        if (total > 0) p['sold_out'] = false;
      });
      await save(p);
    } else if (saved == 'single') {
      setState(() {
        p['size_stock'] = null;
      });
      await save(p);
    }
  }

  Widget stepBtn(Map p, String? size, IconData ic, int d, String key) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(8),
    child: InkWell(
      key: Key(key),
      borderRadius: BorderRadius.circular(8),
      onTap: () => step(p, size, d),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: line, width: 1),
        ),
        child: Icon(ic, size: 20, color: ink),
      ),
    ),
  );

  /// The inline stepper strip for one size (or the whole product when size is null).
  Widget stepper(Map p, String? size) {
    final n = size != null
        ? (((p['size_stock'] as Map?)?[size] as num?) ?? 0).toInt()
        : (((p['stock'] as num?) ?? 0).toInt());
    final pid = '${p['id']}';
    return Padding(
      key: Key('stepper_$pid${size != null ? '_$size' : ''}'),
      padding: const EdgeInsets.only(top: 10),
      child: Row(children: [
        if (size != null) ...[
          Container(
            constraints: const BoxConstraints(minWidth: 34),
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: acc.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              size,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: acc,
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        stepBtn(p, size, Icons.remove, -1, 'stkminus_${pid}_${size ?? 'all'}'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            '$n',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ),
        stepBtn(p, size, Icons.add, 1, 'stkplus_${pid}_${size ?? 'all'}'),
        const SizedBox(width: 10),
        Text(
          n == 0 ? t('soldout') : t('instock').replaceFirst('{n}', '$n'),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mut),
        ),
      ]),
    );
  }

  Widget sizeChip(Map p, String size, int n) {
    final pid = '${p['id']}';
    final open = openStepper.contains('$pid|$size');
    return GestureDetector(
      key: Key('szchip_${pid}_$size'),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          if (open) {
            openStepper.remove('$pid|$size');
          } else {
            openStepper.add('$pid|$size');
          }
        });
      },
      child: Container(
        margin: const EdgeInsets.only(right: 8, top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: open ? acc : line, width: open ? 1.4 : 1),
        ),
        child: Text(
          n == 0 ? '$size · ${t('soldout')}' : '$size · $n',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: n == 0 ? acc : ink,
          ),
        ),
      ),
    );
  }

  Widget row(StockIssue issue, bool last) {
    final p = issue.p;
    final pid = issue.id;
    final img = p['thumb_url'] as String?;
    final problemChips = <Widget>[
      for (final sz in issue.outSizes) sizeChip(p, sz, 0),
      for (final e in issue.lowSizes.entries) sizeChip(p, e.key, e.value),
    ];
    final single = !issue.sizeTracked;
    final sub = issue.kind == 'low'
        ? null
        : single || issue.outSizes.isEmpty
        ? t('soldout')
        : t('sizesout').replaceFirst('{sizes}', issue.outSizes.join(', '));
    final openSizes = openStepper
        .where((k) => k.startsWith('$pid|'))
        .map((k) => k.split('|')[1])
        .toList();
    return Column(
      key: Key('stockrow_$pid'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: widget.onOpen == null ? null : () => widget.onOpen!(p),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F1F1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: img == null
                    ? const Icon(Icons.image_outlined, color: mut, size: 22)
                    : Image.network(
                        img,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                        frameBuilder: fadeFrame,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) =>
                            const Icon(Icons.image_outlined, color: mut, size: 22),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      issue.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    if (sub != null)
                      Text(
                        sub,
                        style: const TextStyle(fontSize: 14, color: mut),
                      ),
                  ],
                ),
              ),
              if (issue.sizeTracked)
                GestureDetector(
                  key: Key('restock_$pid'),
                  onTap: () => restockSheet(issue),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: acc.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      t('restock'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: acc,
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        if (problemChips.isNotEmpty || (single && issue.kind != 'low'))
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (problemChips.isNotEmpty) Wrap(children: problemChips),
                if (single && issue.kind != 'low') stepper(p, null),
                for (final sz in openSizes)
                  if (issue.outSizes.contains(sz) || issue.lowSizes.containsKey(sz))
                    stepper(p, sz),
              ],
            ),
          ),
        if (single && issue.kind == 'low')
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: stepper(p, null),
          ),
        if (!last) const Divider(height: 1, color: line, indent: 72),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (var i = 0; i < widget.issues.length; i++)
        row(widget.issues[i], i == widget.issues.length - 1),
    ]);
  }
}

/// The collapsed "Low stock (n)" row: expands to show each low product with its
/// own restock steppers.
class LowStockSection extends StatefulWidget {
  const LowStockSection({
    super.key,
    required this.shop,
    required this.issues,
    required this.onSaved,
    this.onOpen,
  });

  final Shop shop;
  final List<StockIssue> issues;
  final Future<void> Function() onSaved;
  final void Function(Map product)? onOpen;

  @override
  State<LowStockSection> createState() => _LowStockSectionState();
}

class _LowStockSectionState extends State<LowStockSection> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    if (widget.issues.isEmpty) return const SizedBox.shrink();
    return Column(children: [
      InkWell(
        key: const Key('lowstock_toggle'),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => open = !open);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F1F1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.warning_amber_outlined, color: ink, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                t('lowstock'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
              decoration: BoxDecoration(
                color: ink,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${widget.issues.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              open ? Icons.expand_less : Icons.expand_more,
              color: mut,
            ),
          ]),
        ),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        child: open
            ? Column(children: [
                const Divider(height: 1, color: line, indent: 72),
                StockRows(
                  shop: widget.shop,
                  issues: widget.issues,
                  onSaved: widget.onSaved,
                  onOpen: widget.onOpen,
                ),
              ])
            : const SizedBox.shrink(),
      ),
    ]);
  }
}

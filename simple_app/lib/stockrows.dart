import 'i18n.dart';

/// Low stock means this many or fewer left (but at least 1). Applies per size for
/// size-tracked products, to the total for the rest.
const lowStockMax = 2;

const _sizeOrder = ['XS', 'S', 'M', 'L', 'XL', 'XXL', 'Free'];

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

  /// Short human summary, e.g. "S, M sold out" or "Only 2 left".
  String summary() {
    if (kind == 'low') {
      if (sizeTracked && lowSizes.isNotEmpty) {
        return t('sizeslow').replaceFirst('{sizes}', lowSizes.keys.join(', '));
      }
      final n = (p['stock'] as num?)?.toInt() ?? 0;
      return t('onlyleft').replaceFirst('{n}', '$n');
    }
    return sizeTracked && outSizes.isNotEmpty
        ? t('sizesout').replaceFirst('{sizes}', outSizes.join(', '))
        : t('soldout');
  }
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

/// Products that belong on the Out of stock tab: fully sold out, or with any
/// tracked size at zero. Low stock alone never qualifies. This one rule feeds
/// both the Home action row and the Products tab so they always agree.
List<StockIssue> outIssues(List prods) => [
  for (final i in stockIssues(prods))
    if (i.kind != 'low') i,
];

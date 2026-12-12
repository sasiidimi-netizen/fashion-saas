import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'auth.dart';
import 'controls.dart';
import 'home.dart';
import 'i18n.dart';
import 'imgcache.dart';
import 'stockrows.dart';
import 'theme.dart';

const _sizeChoices = ['XS', 'S', 'M', 'L', 'XL', 'XXL', 'Free'];

/// One confirmation for every destructive tap in the app: same card, same red action, same words.
/// Every delete and every discard goes through here, so the shape can never drift screen to screen.
Future<bool> confirmAction(BuildContext context, String title, String body, String action) =>
    confirmDialog(context, title: title, body: body, action: action);

class ProductsTab extends StatefulWidget {
  const ProductsTab(this.shop, {super.key});
  final Shop shop;
  @override
  State<ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<ProductsTab> {
  List items = [], cats = [];
  bool loading = true;
  // Same hairline as Orders: up while a refresh replaces products already on screen.
  bool refreshing = false;
  DateTime? _refreshFrom;
  void _refreshStart() {
    if (items.isEmpty) return;
    _refreshFrom = DateTime.now();
    if (mounted && !refreshing) setState(() => refreshing = true);
  }

  void _refreshEnd() {
    final from = _refreshFrom;
    if (from == null) return;
    final left = 420 - DateTime.now().difference(from).inMilliseconds;
    Future<void>.delayed(Duration(milliseconds: left < 0 ? 0 : left), () {
      if (mounted) setState(() { refreshing = false; _refreshFrom = null; });
    });
  }

  String? err;
  String sel = 'all'; // 'all' | 'unc' | category id
  final searchC = TextEditingController();
  bool selecting = false;
  final Set<String> picked = {};

  @override
  void initState() {
    super.initState();
    final pj = widget.shop.api.peek('${widget.shop.base}/lite/products'), sj = widget.shop.api.peek('${widget.shop.base}/lite/settings');
    if (pj is Map && sj is Map) { items = pj['products'] as List; cats = sj['categories'] as List; loading = false; } // last answer shows at once, fresh data replaces it
    load();
    widget.shop.tick.addListener(_tick);
    widget.shop.orderPing.addListener(load);
    widget.shop.stockFocus.addListener(_stockFocus);
    searchC.addListener(() {
      if (mounted) setState(() {});
    });
  }

  /// The Out of stock tab exists only after arriving through Home's action row;
  /// leaving the Products tab hides it again.
  bool showOut = false;

  void _tick() {
    if (widget.shop.tab == 1) {
      load();
    } else if (showOut) {
      setState(() {
        showOut = false;
        if (sel == 'out') sel = 'all';
      });
    }
  }

  // Home's "Products out of stock" action asks for the Out of stock tab.
  void _stockFocus() {
    if (widget.shop.stockFocus.value) {
      widget.shop.stockFocus.value = false;
      setState(() {
        showOut = true;
        sel = 'out';
      });
    }
  }

  @override
  void dispose() {
    widget.shop.tick.removeListener(_tick);
    widget.shop.orderPing.removeListener(load);
    widget.shop.stockFocus.removeListener(_stockFocus);
    searchC.dispose();
    super.dispose();
  }

  Future<void> load() async {
    _refreshStart();
    try {
      final both = await Future.wait([
        widget.shop.api.call('GET', '${widget.shop.base}/lite/products'),
        widget.shop.api.call('GET', '${widget.shop.base}/lite/settings'),
      ]);
      final j = both[0] as Map, st = both[1] as Map;
      if (mounted) {
        setState(() {
          items = j['products'] as List;
          cats = st['categories'] as List;
          loading = false;
          err = null;
          if (sel != 'all' &&
              sel != 'unc' &&
              sel != 'out' &&
              !cats.any((c) => (c as Map)['id'] == sel)) {
            sel = 'all';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          err = errText(e);
        });
      }
    } finally {
      _refreshEnd();
    }
  }

  List get shown {
    final q = searchC.text.trim().toLowerCase();
    if (sel == 'out') {
      final ids = {for (final i in outIssues(items)) i.id};
      return items.where((p0) {
        final p = p0 as Map;
        return ids.contains('${p['id']}') &&
            (q.isEmpty ||
                (p['title'] as String? ?? '').toLowerCase().contains(q));
      }).toList();
    }
    return items.where((p0) {
      final p = p0 as Map;
      final okC = sel == 'all'
          ? true
          : sel == 'unc'
          ? p['category_id'] == null
          : p['category_id'] == sel;
      return okC &&
          (q.isEmpty ||
              (p['title'] as String? ?? '').toLowerCase().contains(q));
    }).toList();
  }

  Future<void> open([Map? p]) async {
    Map? prod = p;
    String? notice;
    while (true) {
      final changed = await Navigator.of(context).push<Object>(
        MaterialPageRoute(builder: (_) => ProductEdit(widget.shop, prod, notice: notice)),
      );
      if (changed is! SaveJob) {
        // Back without a full Save: the size-sheet stock save may have landed; refresh anyway.
        load();
        return;
      }
      // Show the saved product in the list at once; the server confirms in the background.
      if (mounted) {
        setState(() {
          final i = items.indexWhere((x) => (x as Map)['id'] == changed.id);
          if (changed.body['_deleted'] == true) { items = [for (final x in items) if ((x as Map)['id'] != changed.id) x]; return; }
          final row = {...(i >= 0 ? items[i] as Map : {'id': changed.id ?? 'pending-${DateTime.now().microsecondsSinceEpoch}'}), ...changed.body};
          items = i >= 0 ? [...items.sublist(0, i), row, ...items.sublist(i + 1)] : [row, ...items];
        });
      }
      final ok = await changed.done;
      if (!mounted) return;
      // the spinner goes away the moment the server confirms; the fresh list follows behind it
      setState(() { items = [for (final x in items) (x as Map)['id'] == changed.id ? ({...x}..remove('_saving')) : x]; });
      if (ok) {
        toast(context, changed.body['_deleted'] == true
            ? t('pdeleted')
            : changed.body['_new'] == true ? t('padded') : t('psaved'));
        load();
        return;
      }
      // A save that failed must not cost the seller their work: drop the row that never landed and
      // open the form again with everything they typed, so Save is the only thing left to do.
      setState(() => items = [for (final x in items) if ((x as Map)['id'] != changed.id) x]);
      toast(context, errText(changed.error ?? Exception('x')));
      prod = {
        if (changed.body['_new'] != true) 'id': changed.id,
        for (final e in changed.body.entries)
          if (!e.key.startsWith('_')) e.key: e.value,
      };
      notice = t('savefail');
    }
  }

  Future<void> newCategory() async {
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          t('newcat'),
          style: const TextStyle(
            fontSize: Tx.dlg,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
        content: TextField(
          key: const Key('newcat_name'),
          controller: c,
          autofocus: true,
          maxLength: 40,
          buildCounter: (
            _, {
            required currentLength,
            required isFocused,
            maxLength,
          }) => null,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              t('no'),
              style: const TextStyle(color: mut, fontSize: Tx.h3),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: acc,
              foregroundColor: Colors.white,
              minimumSize: const Size(88, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: Text(
              t('save'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: Tx.h3),
            ),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    // Show the new category at once; the server answer replaces it, and a failure puts things back.
    if (mounted) setState(() => cats = [...cats, {'id': 'pending-${DateTime.now().microsecondsSinceEpoch}', 'name': name, 'position': 9999}]);
    try {
      await widget.shop.api.call(
        'POST',
        '${widget.shop.base}/lite/categories',
        {'name': name},
      );
      await load();
    } catch (e) {
      if (mounted) { toast(context, errText(e)); await load(); }
    }
  }

  Future<void> manageCats() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ManageCats(widget.shop)));
    load();
  }

  Future<void> movePicked() async {
    final id = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                t('movecat'),
                style: const TextStyle(
                  fontSize: Tx.dlg,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 8),
              for (final Map c in [
                {'id': '', 'name': t('uncat')},
                ...cats,
              ])
                Column(
                  children: [
                    const Divider(height: 1, thickness: 1, color: line),
                    InkWell(
                      key: Key('movecat_${c['id']}'),
                      onTap: () => Navigator.pop(ctx, '${c['id']}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${c['name']}',
                                style: const TextStyle(
                                  fontSize: Tx.h3,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_ios,
                              size: 14,
                              color: mut,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              const Divider(height: 1, thickness: 1, color: line),
            ],
          ),
        ),
      ),
    );
    if (id == null) return;
    // Move the products on screen first, then confirm with the server; on failure reload the real state.
    final ids = picked.toList();
    if (mounted) {
      setState(() {
        items = [for (final x in items) ids.contains((x as Map)['id']) ? {...x, 'category_id': id.isEmpty ? null : id} : x];
        selecting = false;
        picked.clear();
      });
    }
    try {
      await widget.shop.api.call(
        'POST',
        '${widget.shop.base}/lite/products/bulk-category',
        {'product_ids': ids, 'category_id': id.isEmpty ? null : id},
      );
      if (mounted) {
        toast(context, t('movedok'));
        await load();
      }
    } catch (e) {
      if (mounted) { toast(context, errText(e)); await load(); }
    }
  }

  Widget tile(Map p) {
    final img = p['thumb_url'] as String?;
    final id = '${p['id']}';
    final on = picked.contains(id);
    return GestureDetector(
      onLongPress: () => setState(() {
        selecting = true;
        picked.add(id);
      }),
      child: Card1(
        pad: 0,
        onTap: () {
          if (selecting) {
            setState(() {
              on ? picked.remove(id) : picked.add(id);
              if (picked.isEmpty) selecting = false;
            });
          } else {
            open(p);
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: AspectRatio(
              aspectRatio: 1.0,
              // Concentric with the card: card radius minus the 8px inset, so the photo's
              // corners sit parallel to the card's instead of cutting across them.
              child: ClipRRect(
                borderRadius: BorderRadius.circular(kRadiusCard - 8),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: const Color(0xFFF1F1F1),
                      child: img == null && p['_local'] is Uint8List
                          ? Image.memory(filterQuality: FilterQuality.high, p['_local'] as Uint8List, cacheWidth: 600, fit: BoxFit.cover)
                          : img == null
                          // No photo yet is a normal catalogue state, not an error: the tile
                          // wears the product's initial the way the shop and QR tiles do, on a
                          // warmer neutral than the loading grey so it reads as designed.
                          ? ColoredBox(
                              color: const Color(0xFFF4F3EF),
                              child: Center(
                                child: Text(
                                  (p['title'] ?? '').toString().trim().isEmpty
                                      ? 'S'
                                      : (p['title'] ?? '').toString().trim().characters.first.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 34,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0,
                                    // Was #5E5E5E at 42%, which is 1.86:1 on the tile: the first thing a
                                    // seller sees on a photo-less product was barely there. Solid, and
                                    // grey rather than ink, so it still reads as a placeholder.
                                    color: const Color(0xFF6F6F6F),
                                  ),
                                ),
                              ),
                            )
                          : Image.network(filterQuality: FilterQuality.high, 
      frameBuilder: fadeFrame,
      gaplessPlayback: true,
                              img,
                              cacheWidth: 600,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.image_outlined, color: mut),
                            ),
                    ),
                    if (p['sold_out'] == true)
                      Positioned(
                        left: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: ink,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            t('soldout'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: Tx.sm,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    // On the Out of stock tab, name the sizes that are gone.
                    if (sel == 'out' && p['size_stock'] is Map)
                      Builder(builder: (_) {
                        final iss = outIssues([p]);
                        if (iss.isEmpty || iss.first.outSizes.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Positioned(
                          left: 8,
                          bottom: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: line),
                            ),
                            child: Text(
                              iss.first.summary(),
                              style: const TextStyle(
                                color: ink,
                                fontSize: Tx.cap,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      }),
                    if (selecting)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: on ? acc : Colors.white,
                            border: Border.all(
                              color: on ? acc : line,
                              width: 1.4,
                            ),
                          ),
                          child: on
                              ? const Icon(Icons.check, size: 17, color: Colors.white)
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            )),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Two lines are reserved for every name, so the price and stock lines
                  // sit at the same height on both cards in a row and the grid edge stays level.
                  SizedBox(
                    // Two lines reserved at the system text size, so the cards stay level with
                    // each other and the name is never clipped when the phone is set to Large.
                    height: MediaQuery.textScalerOf(context).scale(Tx.h3) * 1.25 * 2,
                    child: Text(
                      '${p['title']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: Tx.h3,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  // The price and the struck-through price share one line. A six-figure price
                  // leaves no room beside it, so the struck price is dropped rather than clipped
                  // at the card edge: a half-drawn "Rs 1,45,9..." reads as a rendering fault.
                  LayoutBuilder(builder: (ctx, cons) {
                    const priceStyle = TextStyle(color: ink, fontSize: Tx.h3, fontWeight: FontWeight.w800, letterSpacing: 0, fontFeatures: [FontFeature.tabularFigures()]);
                    const cmpStyle = TextStyle(color: Color(0xFF9A9A94), fontSize: Tx.cap, decoration: TextDecoration.lineThrough, fontFeatures: [FontFeature.tabularFigures()]);
                    final priceText = rupees(p['price_paise'] as num);
                    final cmp = p['compare_at_paise'] as num?;
                    final hasCmp = cmp != null && cmp > (p['price_paise'] as num);
                    final scaler = MediaQuery.textScalerOf(ctx);
                    final tp = TextPainter(
                      text: TextSpan(text: priceText, style: priceStyle),
                      textDirection: Directionality.of(ctx),
                      maxLines: 1,
                      textScaler: scaler,
                    )..layout();
                    final room = cons.maxWidth - tp.width - 6;
                    final cmpText = hasCmp ? rupees(cmp) : '';
                    final cmpW = hasCmp
                        ? (TextPainter(text: TextSpan(text: cmpText, style: cmpStyle), textDirection: Directionality.of(ctx), maxLines: 1, textScaler: scaler)..layout()).width
                        : 0.0;
                    // Shown whole or not at all: a truncated strike price is worse than none.
                    return Row(children: [
                      Text(priceText, style: priceStyle, maxLines: 1),
                      if (hasCmp && room >= cmpW) ...[
                        const SizedBox(width: 6),
                        Text(cmpText, style: cmpStyle, maxLines: 1),
                      ],
                    ]);
                  }),
                  if (p['stock'] != null && p['sold_out'] != true) ...[
                    const SizedBox(height: 8),
                    StockLine(
                      low: (p['stock'] as num) <= 5,
                      text: ((p['stock'] as num) <= 5
                              ? t('onlyleft')
                              : t('instock'))
                          .replaceFirst('{n}', '${p['stock']}'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = shown;
    return Stack(
      children: [
        Column(
          children: [
            if (selecting)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('sel_close'),
                      onPressed: () => setState(() {
                        selecting = false;
                        picked.clear();
                      }),
                      icon: const Icon(Icons.close, color: ink),
                    ),
                    Text(
                      t('seln').replaceFirst('{n}', '${picked.length}'),
                      style: const TextStyle(
                        fontSize: Tx.h1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              ValueListenableBuilder<String>(
                valueListenable: lang,
                builder: (_, v, _) => TabHead(
                  t('products'),
                  lang: v,
                  onLang: (c) => setLang(widget.shop.api, c),
                  trailing: GestureDetector(
                    key: const Key('cats_manage'),
                    behavior: HitTestBehavior.opaque,
                    onTap: manageCats,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: line, width: 1),
                        ),
                        child: const Icon(Icons.tune, size: 17, color: ink),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                // The reference's search field sits 16dp from the edges, a touch wider than the
                // rows under it (20dp). Kept as measured rather than aligned to the grid.
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SearchField(controller: searchC, fieldKey: const Key('prod_search'), hint: t('searchp')),
              ),
              TabStrip(
                tabs: [
                  TabItem('all', t('all')),
                  TabItem('unc', t('uncat')),
                  if (showOut) TabItem('out', t('outofstock')),
                  for (final Map c in cats) TabItem('${c['id']}', '${c['name']}'),
                ],
                selected: sel,
                onSelect: (id) => setState(() => sel = id),
                keyPrefix: 'catchip',
                trailingLabel: '+ New',
                onTrailing: newCategory,
                trailingKey: const Key('catchip_new'),
              ),
              const SizedBox(height: 4),
              RefreshingBar(on: refreshing),
            ],
            Expanded(
              child: loading
                  ? const SkeletonGrid()
                  : err != null
                  ? Center(child: ErrorState(label: t('retry'), onRetry: load))
                  : items.isEmpty
                  ? Empty(
                      Icons.checkroom_outlined,
                      t('noproducts_t'),
                      t('noproducts'),
                    )
                  : list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              sel == 'unc' && searchC.text.trim().isEmpty
                                  ? t('allcatd')
                                  : sel == 'out' && searchC.text.trim().isEmpty
                                  ? t('noneout')
                                  : searchC.text.trim().isNotEmpty
                                  ? t('nomatch')
                                  : t('nochere'),
                              style: const TextStyle(color: mut, fontSize: Tx.body),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      color: ink,
                      onRefresh: withTap(load),
                      child: GridView.count(
                        crossAxisCount: 2,
                        mainAxisSpacing: 0,
                        crossAxisSpacing: 12,
                        childAspectRatio: (MediaQuery.sizeOf(context).width < 380 ? 0.55 : 0.60) / (1 + (MediaQuery.textScalerOf(context).scale(14) / 14 - 1).clamp(0.0, 1.0) * 0.55),
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 150),
                        children: [for (var i = 0; i < list.length; i++) RepaintBoundary(child: Appear(index: i, child: tile(list[i] as Map)))],
                      ),
                    ),
            ),
          ],
        ),
        // Soft fade under the action button so cards wash out well before they reach it, never
        // chopped hard. Tall enough to reach near-opaque at the button's top edge.
        Positioned(left: 0, right: 0, bottom: 0, height: 168, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [bg.withValues(alpha: 0), bg.withValues(alpha: 0.97)], stops: const [0, 0.45]))))),
        Positioned(
          right: 20,
          bottom: 16,
          left: 20,
          child: selecting
              ? Big(
                  t('movebtn').replaceFirst('{n}', '${picked.length}'),
                  picked.isEmpty ? () {} : movePicked,
                )
              : Big('+  ${t('addproduct')}', () => open()),
        ),
      ],
    );
  }
}

/// Stock status in one treatment on every card: a 12px caption with a status dot.
/// Low stock only changes the colour, never the shape, so the grid stays calm.
class StockLine extends StatelessWidget {
  const StockLine({required this.text, required this.low, super.key});
  final String text;
  final bool low;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            color: low ? const Color(0xFFD08A00) : const Color(0xFFB4B4AE),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: low ? const Color(0xFF8A5A00) : mut,
              fontSize: Tx.cap,
              fontWeight: low ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

/// Small crisp square icon button used on the Manage categories rows.
class SqBtn extends StatelessWidget {
  const SqBtn({
    super.key,
    required this.icon,
    required this.onTap,
    this.color = ink,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 44,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: line, width: 1),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Icon(icon, size: 19, color: onTap == null ? line : color),
    ),
  );
}

class ManageCats extends StatefulWidget {
  const ManageCats(this.shop, {super.key});
  final Shop shop;
  @override
  State<ManageCats> createState() => _ManageCatsState();
}

class _ManageCatsState extends State<ManageCats> {
  List cats = [], prods = [];
  bool loading = true;
  final newC = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final both = await Future.wait([
        widget.shop.api.call('GET', '${widget.shop.base}/lite/settings'),
        widget.shop.api.call('GET', '${widget.shop.base}/lite/products'),
      ]);
      final st = both[0] as Map, j = both[1] as Map;
      if (mounted) {
        setState(() {
          cats = st['categories'] as List;
          prods = j['products'] as List;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => loading = false);
        toast(context, errText(e));
      }
    }
  }

  int countOf(String id) =>
      prods.where((p) => (p as Map)['category_id'] == id).length;

  Future<void> rename(Map c) async {
    final ctl = TextEditingController(text: '${c['name']}');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          t('renq'),
          style: const TextStyle(
            fontSize: Tx.dlg,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
        content: TextField(
          key: const Key('rename_field'),
          controller: ctl,
          autofocus: true,
          maxLength: 40,
          buildCounter: (
            _, {
            required currentLength,
            required isFocused,
            maxLength,
          }) => null,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              t('no'),
              style: const TextStyle(color: mut, fontSize: Tx.h3),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: acc,
              foregroundColor: Colors.white,
              minimumSize: const Size(88, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, ctl.text.trim()),
            child: Text(
              t('save'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: Tx.h3),
            ),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || name == c['name']) return;
    if (mounted) setState(() => cats = [for (final x in cats) (x as Map)['id'] == c['id'] ? {...x, 'name': name} : x]);
    try {
      await widget.shop.api.call(
        'PATCH',
        '${widget.shop.base}/lite/categories/${c['id']}',
        {'name': name},
      );
      await load();
    } catch (e) {
      if (mounted) { toast(context, errText(e)); await load(); }
    }
  }

  Future<void> move(Map c, String dir) async {
    final i = cats.indexWhere((x) => (x as Map)['id'] == c['id']);
    final j = dir == 'up' ? i - 1 : i + 1;
    if (i >= 0 && j >= 0 && j < cats.length && mounted) {
      setState(() { final l = [...cats]; final tmp = l[i]; l[i] = l[j]; l[j] = tmp; cats = l; });
    }
    try {
      await widget.shop.api.call(
        'POST',
        '${widget.shop.base}/lite/categories/${c['id']}/move',
        {'dir': dir},
      );
      await load();
    } catch (e) {
      if (mounted) { toast(context, errText(e)); await load(); }
    }
  }

  Future<void> del(Map c) async {
    final ok = await confirmAction(context, t('delcatq'), t('delcatb'), t('delete'));
    if (!ok) return;
    if (mounted) { setState(() => cats = [for (final x in cats) if ((x as Map)['id'] != c['id']) x]); toast(context, t('catdeleted')); }
    try {
      await widget.shop.api.call(
        'DELETE',
        '${widget.shop.base}/lite/categories/${c['id']}',
      );
      await load();
    } catch (e) {
      if (mounted) { toast(context, errText(e)); await load(); }
    }
  }

  Future<void> add() async {
    final n = newC.text.trim();
    if (n.isEmpty) return;
    newC.clear();
    if (mounted) setState(() => cats = [...cats, {'id': 'pending-${DateTime.now().microsecondsSinceEpoch}', 'name': n, 'position': 9999}]);
    try {
      await widget.shop.api.call(
        'POST',
        '${widget.shop.base}/lite/categories',
        {'name': n},
      );
      await load();
    } catch (e) {
      if (mounted) { toast(context, errText(e)); await load(); }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('mancats'))),
    body: loading
        ? const SkeletonList(count: 4)
        : ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
            children: [
              for (var i = 0; i < cats.length; i++) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: line, width: 1),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${(cats[i] as Map)['name']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: Tx.h3,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              t('prodsn').replaceFirst(
                                '{n}',
                                '${countOf('${(cats[i] as Map)['id']}')}',
                              ),
                              style: const TextStyle(fontSize: Tx.sm, color: mut),
                            ),
                          ],
                        ),
                      ),
                      SqBtn(
                        key: Key('cat_edit_$i'),
                        icon: Icons.edit_outlined,
                        onTap: () => rename(cats[i] as Map),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 40,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: line, width: 1),
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: InkWell(
                                key: Key('cat_up_$i'),
                                onTap: i == 0
                                    ? null
                                    : () => move(cats[i] as Map, 'up'),
                                child: Icon(
                                  Icons.keyboard_arrow_up,
                                  size: 20,
                                  color: i == 0 ? line : ink,
                                ),
                              ),
                            ),
                            const Divider(height: 1, thickness: 1, color: line),
                            Expanded(
                              child: InkWell(
                                key: Key('cat_down_$i'),
                                onTap: i == cats.length - 1
                                    ? null
                                    : () => move(cats[i] as Map, 'down'),
                                child: Icon(
                                  Icons.keyboard_arrow_down,
                                  size: 20,
                                  color: i == cats.length - 1 ? line : ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SqBtn(
                        key: Key('cat_del_$i'),
                        icon: Icons.delete_outline,
                        color: const Color(0xFF8E0B21),
                        onTap: () => del(cats[i] as Map),
                      ),
                    ],
                  ),
                ),
              ],
              if (cats.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: line),
                  ),
                  child: Column(
                    children: [
                      Text(
                        t('nocat'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: Tx.h3,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t('nocathint'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: Tx.sm, color: mut, height: 1.35),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: line),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.info_outline, size: 17, color: mut),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        t('catnote'),
                        style: const TextStyle(
                          fontSize: Tx.sm,
                          height: 1.35,
                          color: ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: newC,
                      style: TxStyles.h3,
                      decoration: InputDecoration(hintText: t('newcat')),
                      maxLength: 40,
                      buildCounter: (
                        _, {
                        required currentLength,
                        required isFocused,
                        maxLength,
                      }) => null,
                      onSubmitted: (_) => add(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 56,
                    height: 56,
                    child: Material(
                      color: ink,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        key: const Key('cat_add'),
                        borderRadius: BorderRadius.circular(16),
                        onTap: add,
                        child: const Icon(Icons.add, color: Colors.white, size: 24),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
  );
}

/// A product save running in the background after the form has closed.
String _newId() {
  final r = math.Random.secure();
  String h(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
  return '${h(8)}-${h(4)}-4${h(3)}-${'89ab'[r.nextInt(4)]}${h(3)}-${h(12)}';
}

class SaveJob {
  SaveJob(this.id, this.body, this.done);
  final String? id;
  final Map<String, dynamic> body;
  final Future<bool> done;
  Object? error;
}

class ProductEdit extends StatefulWidget {
  const ProductEdit(this.shop, this.product, {this.copy = false, this.notice, super.key});
  final Shop shop;
  final Map? product;
  final bool copy;
  final String? notice; // why this form is back (a save that failed), shown above the fields
  @override
  State<ProductEdit> createState() => _ProductEditState();
}

class _ProductEditState extends State<ProductEdit> {
  final title = TextEditingController(),
      desc = TextEditingController(),
      price = TextEditingController(),
      newColour = TextEditingController(),
      newCat = TextEditingController(),
      stock = TextEditingController(),
      offer = TextEditingController();
  Set<String> sizes = {}, colours = {};
  Map<String, int>? sizeStock; // non-null = stock tracked per size ('Free of size' tracked under 'Free')
  bool soldOut = false, busy = false;
  List existing = [], cats = [];
  final List<Uint8List> fresh = [];
  String? catId, badF; // badF: which field failed validation (red outline plus a line saying what to fix)
  final _gTitle = GlobalKey(), _gPrice = GlobalKey(), _gOffer = GlobalKey(), _gStock = GlobalKey();
  final _sc = ScrollController();

  /// Marks the field that needs fixing and brings it into view, so Save never fails off-screen.
  /// The form is a lazy list, so an off-screen field has no context yet: scroll by position instead.
  void _bad(String f) {
    setState(() => badF = f);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_sc.hasClients) return;
      final to = f == 'stock' ? _sc.position.maxScrollExtent : 0.0;
      _sc.animateTo(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    });
  }
  bool _dirty =
      false; // anything changed since the form opened or was last saved
  /// Sizes the seller typed that are not in the presets. They live on the row so they can be
  /// picked and unpicked like the rest, instead of vanishing the moment they are deselected.
  final Set<String> _extra = {};

  void mark() {
    if (!_dirty) setState(() => _dirty = true);
  }

  /// A size the preset list does not carry: the seller types it and it becomes one of the chips.
  /// The save path already sends any size outside the presets, so this is only the way in.
  Future<void> addSize() async {
    final ctl = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Add a size', style: TextStyle(fontSize: Tx.dlg, fontWeight: FontWeight.w700, letterSpacing: 0)),
        content: TextField(
          key: const Key('add_size_field'),
          controller: ctl,
          autofocus: true,
          maxLength: 12,
          textCapitalization: TextCapitalization.characters,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
          decoration: const InputDecoration(hintText: 'For example 3XL or 28'),
          onSubmitted: (x) => Navigator.pop(ctx, x),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: mut, fontSize: Tx.h3))),
          FilledButton(
            key: const Key('add_size_save'),
            style: FilledButton.styleFrom(backgroundColor: ink, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, ctl.text),
            child: const Text('Add', style: TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    final s = (v ?? '').trim().toUpperCase();
    if (s.isEmpty || !mounted) return;
    if (sizes.contains(s) || _sizeChoices.contains(s) || _extra.contains(s)) return; // already there
    setState(() {
      _extra.add(s);
      sizes.remove('Free');
      sizes.add(s);
      sizeStock?.putIfAbsent(s, () => 0);
      mark();
    });
  }

  /// Takes a size off the product. A size the seller typed also leaves the row; a preset stays as a
  /// chip, unpicked. Stock that belongs to the size is never thrown away silently: when it holds a
  /// count, the dialog names the count and asks first.
  Future<void> removeSize() async {
    final onProduct = <String>[
      ..._sizeChoices.where(sizes.contains),
      ...sizes.where((s) => !_sizeChoices.contains(s)),
    ];
    if (onProduct.isEmpty) {
      toast(context, 'No sizes on this product yet.');
      return;
    }
    final pick = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Remove a size', style: TextStyle(fontSize: Tx.dlg, fontWeight: FontWeight.w700, letterSpacing: 0)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Pick the size to take off this product.', style: TextStyle(fontSize: Tx.body, color: mut, height: 1.4)),
            const SizedBox(height: 8),
            for (final s in onProduct)
              ListTile(
                key: Key('remove_size_$s'),
                contentPadding: EdgeInsets.zero,
                title: Text(s == 'Free' ? 'Free of size' : s, style: const TextStyle(fontSize: Tx.h3, color: ink)),
                trailing: Text('${sizeStock?[s] ?? 0} in stock', style: const TextStyle(fontSize: Tx.sm, color: mut)),
                onTap: () => Navigator.pop(ctx, s),
              ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: mut, fontSize: Tx.h3))),
        ],
      ),
    );
    if (pick == null || !mounted) return;
    final qty = sizeStock?[pick] ?? 0;
    if (qty > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Remove this size?', style: TextStyle(fontSize: Tx.dlg, fontWeight: FontWeight.w700, letterSpacing: 0)),
          content: Text(
            '${pick == 'Free' ? 'Free of size' : pick} has $qty in stock. Removing the size removes that stock count from the product.',
            style: const TextStyle(fontSize: Tx.body, height: 1.45, color: mut),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it', style: TextStyle(color: mut, fontSize: Tx.h3))),
            FilledButton(
              key: const Key('remove_size_confirm'),
              style: FilledButton.styleFrom(backgroundColor: ink, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove', style: TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() {
      sizes.remove(pick);
      sizeStock?.remove(pick);
      _extra.remove(pick);
      if (sizeStock != null && sizeStock!.isEmpty) sizeStock = null;
      mark();
    });
  }

  String? get pid => widget.copy ? null : widget.product?['id'] as String?;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p != null) {
      title.text = '${p['title']}';
      desc.text = '${p['description'] ?? ''}';
      final pr = p['price_paise'] as num;
      String rs(num v) =>
          v % 100 == 0 ? '${v ~/ 100}' : (v / 100).toStringAsFixed(2);
      final cmp = p['compare_at_paise'] as num?;
      if (cmp != null && cmp > pr) {
        price.text = rs(cmp);
        offer.text = rs(pr);
      } else {
        price.text = rs(pr);
      }
      sizes = {...((p['options'] as List?) ?? []).cast<String>()};
      colours = widget.copy
          ? {}
          : {...((p['colors'] as List?) ?? []).cast<String>()};
      soldOut = widget.copy ? false : p['sold_out'] == true;
      if (!widget.copy && p['size_stock'] is Map) {
        sizeStock = { for (final e in (p['size_stock'] as Map).entries) '${e.key}': (e.value as num).toInt() };
        soldOut = false; // per-size mode: all counts at 0 already shows Sold out, so the two switches never start both on
      }
      if (p['stock'] != null) stock.text = '${p['stock']}';
      catId = p['category_id'] as String?;
      if (!widget.copy && p['id'] != null) loadImages();
    }
    // Only real text edits count as unsaved work: a caret moving in a field is not a change.
    for (final c in [title, desc, price, offer, stock, newCat]) {
      final seen = c.text;
      c.addListener(() {
        if (c.text != seen) mark();
      });
    }
    loadCats();
  }

  bool imgsLoading = false; // edit form: the saved photos are still on their way

  Future<void> loadImages() async {
    imgsLoading = true;
    final id = pid;
    // Whatever this phone already has is painted first, without holding up the screen.
    if (id != null) unawaited(paintFromDevice(id));
    try {
      final j = await widget.shop.api.call(
        'GET',
        '${widget.shop.base}/products/$pid/images',
      ) as Map;
      final list = j['images'] as List;
      if (mounted) setState(() { existing = list; imgsLoading = false; });
      if (id != null) unawaited(rememberPhotoList(id, list));
      unawaited(warmAndRepaint(list));
    } catch (_) { if (mounted) setState(() => imgsLoading = false); }
  }

  /// The photo strip this phone showed last time, painted before the server answers.
  Future<void> paintFromDevice(String id) async {
    final known = await cachedPhotoList(id);
    if (known == null || known.isEmpty || !mounted || existing.isNotEmpty) return;
    await warmPhotos([for (final im in known) '${(im as Map)['thumb_url'] ?? im['url'] ?? ''}']);
    if (mounted && existing.isEmpty) {
      setState(() { existing = known; imgsLoading = false; });
    }
  }

  /// Photos already on this phone are pulled off the disk, then the strip repaints
  /// from those bytes instead of waiting for each picture to download again.
  Future<void> warmAndRepaint(List list) async {
    await warmPhotos([for (final im in list) '${(im as Map)['thumb_url'] ?? (im)['url'] ?? ''}']);
    if (mounted) setState(() {});
  }

  Future<void> loadCats() async {
    try {
      final j = await widget.shop.api.call(
        'GET',
        '${widget.shop.base}/lite/settings',
      ) as Map;
      if (mounted) {
        setState(() {
          cats = j['categories'] as List;
          if (catId != null && !cats.any((c) => c['id'] == catId)) catId = null;
        });
      }
    } catch (_) {}
  }

  /// Four photos per product is the rule. The gallery opens in multi-select, and it only
  /// lets him pick as many as there is still room for, so a product never goes over four.
  static const int maxPhotos = 4;

  int get photoRoom => maxPhotos - (existing.length + fresh.length);

  Future<void> addPhoto() async {
    final room = photoRoom;
    if (room <= 0) {
      toast(context, 'A product can have up to $maxPhotos photos.');
      return;
    }
    try {
      final files = await ImagePicker().pickMultiImage(
        maxWidth: 1080,
        imageQuality: 72,
        limit: room,
      );
      if (files.isEmpty) return;
      final got = <Uint8List>[];
      for (final f in files.take(room)) {
        got.add(await f.readAsBytes());
      }
      if (!mounted) return;
      setState(() {
        fresh.addAll(got);
        mark();
      });
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> removeExisting(Map im) async {
    // The photo leaves the strip at once; a failure puts it back with a message.
    final before = existing;
    setState(() { existing = [for (final x in existing) if ((x as Map)['id'] != im['id']) x]; });
    try {
      await widget.shop.api.call(
        'DELETE',
        '${widget.shop.base}/products/$pid/images/${im['id']}',
      );
      mark();
      await loadImages();
    } catch (e) {
      if (mounted) { setState(() => existing = before); toast(context, errText(e)); }
    }
  }

  Future<void> deleteCat() async {
    final pc = _catPending;
    if (pc != null) { await pc; if (!mounted) return; } // a category that is still being saved gets its real id first
    final id = catId;
    if (id == null) return;
    final ok = await confirmAction(context, t('delcatq'), t('delcatb'), t('delete'));
    if (!ok || !mounted) return;
    // Optimistic: the chip goes at once; a refusal brings it back.
    final before = List.of(cats);
    setState(() {
      cats = cats.where((c) => (c as Map)['id'] != id).toList();
      catId = null;
      mark();
    });
    toast(context, t('catdeleted'));
    try {
      await widget.shop.api.call(
        'DELETE',
        '${widget.shop.base}/lite/categories/$id',
      );
    } catch (e) {
      if (mounted) {
        setState(() { cats = before; catId = id; });
        toast(context, errText(e));
        await loadCats();
      }
    }
  }

  Future<void>? _catPending; // a new category still being saved: Save waits for it
  /// Optimistic: the chip shows up selected at once, the server saves in the background, a failure takes it back with a message.
  Future<void> makeCat() {
    final n = newCat.text.trim();
    if (n.isEmpty) return Future.value();
    final tmp = 'tmp_${DateTime.now().microsecondsSinceEpoch}';
    final prevCat = catId;
    newCat.clear();
    setState(() {
      cats = [...cats, {'id': tmp, 'name': n}];
      catId = tmp;
      mark();
    });
    final f = () async {
      try {
        final r = await widget.shop.api.call(
          'POST',
          '${widget.shop.base}/lite/categories',
          {'name': n},
        ) as Map;
        if (!mounted) return;
        final id = r['id'] as String?;
        setState(() {
          cats = [for (final c in cats) (c as Map)['id'] == tmp ? {'id': id ?? tmp, 'name': r['name'] ?? n} : c];
          if (catId == tmp) catId = id;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          cats = [for (final c in cats) if ((c as Map)['id'] != tmp) c];
          if (catId == tmp) catId = prevCat;
          if (newCat.text.isEmpty) newCat.text = n; // the name comes back so nothing has to be typed again
        });
        toast(context, errText(e));
      }
    }();
    _catPending = f;
    return f;
  }

  bool _submitted = false; // a fast double tap on Save must not create the product twice
  Future<void> save() async {
    if (_submitted) return;
    final pc = _catPending;
    if (pc != null) { await pc; if (!mounted) return; }
    if (catId != null && catId!.startsWith('tmp_')) catId = null;
    final paise = parseRupees(price.text);
    if (title.text.trim().isEmpty) {
      _bad('title');
      return;
    }
    if (paise == null) {
      _bad('price');
      return;
    }
    final offerPaise = offer.text.trim().isEmpty
        ? null
        : parseRupees(offer.text);
    if (offer.text.trim().isNotEmpty &&
        (offerPaise == null || offerPaise >= paise)) {
      _bad('offer');
      return;
    }
    final st = stock.text.trim();
    if (sizeStock == null &&
        st.isNotEmpty &&
        (int.tryParse(st) == null ||
            int.parse(st) < 0 ||
            int.parse(st) > 100000)) {
      _bad('stock');
      return;
    }
    setState(() {
      busy = true;
      badF = null;
    });
    final order = [
      ..._sizeChoices,
      ...sizes.where((s) => !_sizeChoices.contains(s)),
    ];
    final body = {
      'title': title.text.trim(),
      'description': desc.text.trim(),
      'price_paise': offerPaise ?? paise,
      'compare_at_paise': offerPaise == null ? null : paise,
      'options': [
        for (final s in order)
          if (sizes.contains(s)) s,
      ],
      'colors': colours.toList(),
      'sold_out': soldOut,
      'stock': stock.text.trim().isEmpty
          ? null
          : int.tryParse(stock.text.trim()),
      'size_stock': sizeStock,
      'category_id': catId,
    };
    // Close the form at once; the server work finishes in the background and the list shows the result.
    _submitted = true;
    final photos = List<Uint8List>.of(fresh);
    final shop = widget.shop;
    final editing = pid;
    final newId = editing ?? _newId();
    final job = SaveJob(newId, {
      'title': body['title'], 'description': body['description'], 'price_paise': body['price_paise'],
      'compare_at_paise': body['compare_at_paise'], 'options': body['options'], 'colors': body['colors'],
      'sold_out': body['sold_out'], 'stock': body['stock'], 'size_stock': body['size_stock'], 'category_id': body['category_id'],
      '_new': editing == null,
      if (photos.isNotEmpty) '_local': photos.first, '_saving': true,
    }, Future.value(true));
    // The id is chosen here so the photos leave at the same moment as the create call (no waiting for the product first).
    if (editing == null) body['id'] = newId;
    final done = () async {
      try {
        Future<bool> one(int n, Uint8List bytes) async {
          for (var tries = 0; tries < 3; tries++) {
            try {
              final r = await shop.api.upload('${shop.base}/products/$newId/images?order=$n', bytes);
              // Keep the picture on the phone: opening the product again paints it at once.
              if (r is Map) {
                final u = '${r['thumb_url'] ?? r['url'] ?? ''}';
                if (u.isNotEmpty) unawaited(rememberPhoto(u, bytes));
              }
              return true;
            } on ApiError catch (e) {
              if (e.status != 502 && e.status != 404 && e.status != 0) return false; // only provider hiccups and "product not there yet" are retried
            } catch (_) {}
            await Future.delayed(Duration(milliseconds: 600 * (tries + 1)));
          }
          return false;
        }
        final photoJobs = [for (final en in photos.asMap().entries) one(en.key, en.value)];
        if (editing == null) {
          await shop.api.call('POST', '${shop.base}/lite/products', body);
        } else {
          await shop.api.call('PATCH', '${shop.base}/lite/products/$newId', body);
        }
        final results = await Future.wait(photoJobs);
        if (results.any((ok) => !ok)) { job.error = Exception('photo'); return false; }
        return true;
      } catch (e) {
        job.error = e;
        return false;
      }
    }();
    final real = SaveJob(newId, job.body, done)..error = null;
    // keep error reporting on the object the parent holds
    done.then((_) => real.error = job.error);
    setState(() => _dirty = false);
    Navigator.pop(context, real);
  }

  Future<void> remove() async {
    final pname = title.text.trim();
    final ok = await confirmAction(
      context,
      t('deleteq'),
      pname.isEmpty ? t('deleteb') : '"$pname". ${t('deleteb')}',
      t('delete'),
    );
    if (!ok) return;
    final shop = widget.shop, id = pid;
    final job = SaveJob(id, {'_deleted': true}, () async {
      try {
        await shop.api.call('DELETE', '${shop.base}/lite/products/$id');
        return true;
      } catch (_) {
        return false;
      }
    }());
    if (mounted) Navigator.pop(context, job);
  }

  Widget hint(String s) => Padding(
        padding: const EdgeInsets.only(left: 4, top: 6),
        child: Text(s, style: const TextStyle(color: mut, fontSize: Tx.body)),
      );

  Widget fieldErr(String k, String msg) => badF == k
      ? Padding(
          padding: const EdgeInsets.only(left: 4, top: 6),
          child: Text(msg, style: const TextStyle(color: Color(0xFF8E0B21), fontSize: Tx.sm)),
        )
      : const SizedBox.shrink();

  // Field label: ink and semibold, so it reads as the label and the grey line under it as help.
  Widget label(String s) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8, top: 16),
    child: Text(s, style: const TextStyle(color: ink, fontSize: Tx.sm, fontWeight: FontWeight.w600)),
  );

  List<String> sizeOrder([Map<String, int>? m]) {
    final src = m ?? sizeStock ?? const <String, int>{};
    return [
      for (final sz in _sizeChoices)
        if (src.containsKey(sz)) sz,
      for (final sz in src.keys)
        if (!_sizeChoices.contains(sz)) sz,
    ];
  }

  Widget sizeLine(String sz) {
    final n = sizeStock?[sz] ?? 0;
    return Padding(
      key: Key('sizerow_$sz'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Container(
          constraints: const BoxConstraints(minWidth: 34),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: acc.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
          alignment: Alignment.center,
          child: Text(sz, style: const TextStyle(fontSize: Tx.body, fontWeight: FontWeight.w700, color: acc)),
        ),
        const Spacer(),
        Text(
          n == 0 ? t('soldout') : '$n',
          style: TextStyle(fontSize: n == 0 ? Tx.body : Tx.h3, fontWeight: FontWeight.w700, color: n == 0 ? acc : ink),
        ),
      ]),
    );
  }

  // Saves only the per-size stock change, in the background, without closing the form.
  Future<void> saveStockOnly() async {
    try {
      // Sizes picked in the form go along with the counts: the server checks every tracked size
      // against the product's sizes, so a newly picked size must travel in the same call.
      final order = [..._sizeChoices, ...sizes.where((s) => !_sizeChoices.contains(s))];
      await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/products/$pid', {
        'options': [for (final s in order) if (sizes.contains(s)) s],
        'size_stock': sizeStock,
      });
      if (mounted) {
        setState(() => _dirty = false); // the change that marked the page dirty is now saved
        toast(context, t('saved'));
      }
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> openSizeSheet() async {
    final order = sizeStock != null
        ? sizeOrder()
        : [
            for (final sz in _sizeChoices)
              if (sizes.contains(sz)) sz,
            for (final sz in sizes)
              if (!_sizeChoices.contains(sz)) sz,
          ];
    // No sizes yet: the sheet has nothing to show, so say why instead of a dead tap.
    if (order.isEmpty) {
      toast(context, t('size_stock_needs_sizes'));
      return;
    }
    final initial = {for (final sz in order) sz: sizeStock?[sz] ?? 0};
    final saved = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (c) => SizeStockSheet(order: order, initial: initial, canSingle: sizeStock != null),
    );
    if (!mounted) return;
    if (saved is Map<String, int>) {
      setState(() {
        sizeStock = saved;
        soldOut = false; // per-size stock and the Sold out switch exclude each other
        badF = null;
        mark();
      });
      // Editing an existing product: the sheet's Save saves just the stock change at once,
      // in the background, and the page STAYS open. Other edits still go through the main Save.
      if (pid != null && !widget.copy) await saveStockOnly();
    } else if (saved == 'single') {
      setState(() {
        sizeStock = null;
        badF = null;
        mark();
      });
    }
  }

  Widget chip(String s, bool on, VoidCallback tap) => GestureDetector(
    onTap: tap,
    child: Container(
      constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: on ? acc : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: on ? acc : line, width: 1),
      ),
      child: Text(
        s == 'Free' ? 'Free of size' : s,
        style: TxStyles.h3.copyWith(color: on ? Colors.white : ink),
      ),
    ),
  );

  Widget photoBox(Widget child, VoidCallback? onX) => Stack(
    children: [
      Container(
        width: 96,
        height: 96,
        margin: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F1F1),
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
      if (onX != null)
        Positioned(
          right: 14,
          top: 4,
          child: GestureDetector(
            onTap: onX,
            child: const CircleAvatar(
              radius: 13,
              backgroundColor: ink,
              child: Icon(Icons.close, size: 16, color: Colors.white),
            ),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final photoCount = existing.length + fresh.length;
    // A back tap must not silently throw away what the seller typed: the arrow, the phone's back
    // and the browser's back all come through here.
    return PopScope(
      canPop: !_dirty || busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || busy || !mounted) return;
        final nav = Navigator.of(context);
        final leave = await confirmAction(context, t('discardq'), t('discardb'), t('discard'));
        if (leave && mounted) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(pid == null ? t('addproduct') : t('editproduct')),
          actions: [
            if (_dirty) unsavedChip,
            if (pid != null)
              IconButton(
                onPressed: busy ? null : remove,
                icon: const Icon(Icons.delete_outline_outlined),
                tooltip: t('delete'),
              ),
          ],
        ),
        // Save stays on screen: the form is long, and the primary action should never be something
        // you have to scroll to find. It also keeps it above the keyboard on a short viewport.
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            decoration: const BoxDecoration(
              color: bg,
              border: Border(top: BorderSide(color: line)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Big(t('save'), save, busy: busy),
          ),
        ),
        body: ListView(
          controller: _sc,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            if (widget.notice != null)
              Container(
                margin: const EdgeInsets.only(top: 8, bottom: 14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDECEF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF3C6CE)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.error_outline, size: 18, color: Color(0xFF8E0B21)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(widget.notice!, style: const TextStyle(color: Color(0xFF8E0B21), fontSize: Tx.body, height: 1.35))),
                  ],
                ),
              ),
            if (photoCount == 0 && imgsLoading)
              // The cover photo the list already painted stands in for the strip while the rest load,
              // so the area is never blank and the form does not jump when the photos arrive.
              widget.product?['thumb_url'] != null
                  ? SizedBox(
                      height: 100,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          photoBox(
                            photoImage('${widget.product!['thumb_url']}', frameBuilder: fadeFrame, cacheWidth: 600),
                            null,
                          ),
                        ],
                      ),
                    )
                  : SkeletonScope(child: Container(height: 150, margin: const EdgeInsets.only(bottom: 4), decoration: BoxDecoration(color: const Color(0xFFE3E3E3), borderRadius: BorderRadius.circular(12))))
            else if (photoCount == 0)
              UploadCard(label: t('addphotos_t'), hint: t('addphotos_s').replaceFirst('{n}', '$maxPhotos'), height: 150, onTap: addPhoto)
            else
              SizedBox(
                height: 100,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final im in existing)
                      photoBox(
                        photoImage(
                          '${(im as Map)['thumb_url'] ?? im['url']}',
                          frameBuilder: fadeFrame,
                          cacheWidth: 600,
                        ),
                        () => removeExisting(im),
                      ),
                    for (var i = 0; i < fresh.length; i++)
                      photoBox(
                        Image.memory(filterQuality: FilterQuality.high, fresh[i], fit: BoxFit.cover),
                        () => setState(() {
                          fresh.removeAt(i);
                          mark();
                        }),
                      ),
                    if (photoCount < maxPhotos)
                      Padding(padding: const EdgeInsets.only(left: 2), child: UploadCard(label: photoCount == 0 ? 'Add photos' : 'Add ($photoCount/$maxPhotos)', hint: '', width: 96, height: 96, compact: true, onTap: addPhoto)),
                  ],
                ),
              ),
            KeyedSubtree(key: _gTitle, child: label(t('name'))),
            TextField(
              key: const Key('f_title'),
              controller: title,
              style: TxStyles.h3,
              maxLength: 100,
              onChanged: (_) {
                if (badF == 'title') setState(() => badF = null);
              },
              decoration: badFieldDec(badF == 'title'),
              buildCounter: (
                _, {
                required currentLength,
                required isFocused,
                maxLength,
              }) => null,
            ),
            fieldErr('title', t('e_title')),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                t('colourhint'),
                style: const TextStyle(color: mut, fontSize: Tx.body),
              ),
            ),
            KeyedSubtree(key: _gPrice, child: label(t('price'))),
            TextField(
              key: const Key('f_price'),
              controller: price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TxStyles.h3,
              onChanged: (_) {
                if (badF == 'price') setState(() => badF = null);
              },
              decoration: badFieldDec(badF == 'price'),
            ),
            fieldErr('price', t('e_price')),
            hint(t('pricehint')),
            KeyedSubtree(key: _gOffer, child: label(t('offer'))),
            TextField(
              key: const Key('f_offer'),
              controller: offer,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TxStyles.h3,
              onChanged: (_) {
                if (badF == 'offer') setState(() => badF = null);
              },
              decoration: badFieldDec(badF == 'offer'),
            ),
            fieldErr('offer', t('offer_bad')),
            hint(t('offerhint')),
            label(t('pdesc')),
            TextField(
              key: const Key('f_desc'),
              controller: desc,
              style: TxStyles.h3,
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              buildCounter: (
                _, {
                required currentLength,
                required isFocused,
                maxLength,
              }) => null,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                t('pdeschint'),
                style: const TextStyle(color: mut, fontSize: Tx.body),
              ),
            ),
            // Fixed-height heading row: "Delete this category" shows up beside the title, so picking a chip never moves the form.
            SizedBox(
              height: 48,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: label(t('category'))),
                  if (catId != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: TextButton.icon(
                        key: const Key('del_cat'),
                        onPressed: deleteCat,
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 36), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                        icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFF8E0B21)),
                        label: Text(
                          t('delcat'),
                          style: const TextStyle(color: Color(0xFF8E0B21), fontSize: Tx.sm, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                chip(
                  t('none'),
                  catId == null,
                  () => setState(() {
                    catId = null;
                    mark();
                  }),
                ),
                for (final c in cats)
                  chip(
                    '${(c as Map)['name']}',
                    catId == c['id'],
                    () => setState(() {
                      catId = c['id'] as String;
                      mark();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: newCat,
                    style: TxStyles.h3,
                    decoration: InputDecoration(hintText: t('newcat')),
                    maxLength: 30,
                    buildCounter: (
                      _, {
                      required currentLength,
                      required isFocused,
                      maxLength,
                    }) => null,
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 56,
                  height: 56,
                  child: Material(
                    color: ink,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: makeCat,
                      child: const Icon(Icons.add, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
            if (sizeStock == null) ...[
              KeyedSubtree(key: _gStock, child: label(t('stock'))),
              TextField(
                controller: stock,
                enabled: !soldOut,
                keyboardType: TextInputType.number,
                style: TxStyles.h3,
                onChanged: (_) {
                  if (badF == 'stock') setState(() => badF = null);
                },
                decoration: badFieldDec(badF == 'stock'),
              ),
              fieldErr('stock', t('stock_bad')),
              hint(t('stockhint')),
            ],
            label(t('sizes')),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final s in _sizeChoices)
                  chip(
                    s,
                    sizes.contains(s),
                    () => setState(() {
                      if (sizes.contains(s)) {
                        sizes.remove(s);
                        sizeStock?.remove(s);
                        if (sizeStock != null && sizeStock!.isEmpty) sizeStock = null;
                      } else {
                        if (s == 'Free') { sizes.clear(); sizeStock?.clear(); }
                        else { sizes.remove('Free'); sizeStock?.remove('Free'); }
                        sizes.add(s);
                        sizeStock?.putIfAbsent(s, () => 0);
                      }
                      mark();
                    }),
                  ),
                // Sizes the seller typed. They behave exactly like the presets: tap to pick, tap
                // again to unpick. The chip stays on the row so it can be picked again.
                for (final s in _extra)
                  chip(s, sizes.contains(s), () => setState(() {
                    if (sizes.contains(s)) {
                      sizes.remove(s);
                      sizeStock?.remove(s);
                    } else {
                      sizes.remove('Free');
                      sizes.add(s);
                      sizeStock?.putIfAbsent(s, () => 0);
                    }
                    mark();
                  })),
                // The presets are not the whole world: a seller with 3XL or a 28 has to be able to
                // say so. It becomes an ordinary chip, and the save path already carries it.
                chip('+ Add size', false, addSize),
                // The way back out, in the same shape: a size he typed leaves the row, a preset only
                // stops being picked, and stock with a count in it asks before it goes.
                if (sizes.isNotEmpty) chip('- Remove size', false, removeSize),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Card1(
                pad: 6,
                child: SwitchListTile(
                  key: const Key('size_setup'),
                  value: sizeStock != null,
                  onChanged: (sizeStock == null && sizes.isEmpty)
                      ? null
                      : (v) {
                          HapticFeedback.selectionClick();
                          if (v) {
                            openSizeSheet();
                          } else {
                            setState(() {
                              sizeStock = null;
                              badF = null;
                              mark();
                            });
                          }
                        },
                  title: Text(
                    t('tracksizes').replaceAll('?', ''),
                    style: (sizeStock == null && sizes.isEmpty)
                        ? TxStyles.h3.copyWith(color: mut)
                        : TxStyles.h3,
                  ),
                  // A switch that is off and a switch that is disabled look identical. Say which
                  // this is, so a seller is not left tapping a control that cannot move yet.
                  subtitle: (sizeStock == null && sizes.isEmpty)
                      ? Text(
                          'Pick at least one size above first.',
                          style: TextStyle(fontSize: Tx.sm, color: mut),
                        )
                      : null,
                  activeThumbColor: Colors.white,
                  activeTrackColor: acc,
                ),
              ),
            ),
            if (sizeStock != null) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8, top: 16),
                child: Row(children: [
                  Text(t('stockpersize'), style: const TextStyle(color: mut, fontSize: Tx.body)),
                  const Spacer(),
                  GestureDetector(
                    key: const Key('size_edit'),
                    onTap: openSizeSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: acc.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.edit_outlined, size: 14, color: acc),
                        const SizedBox(width: 5),
                        Text(t('edit'), style: const TextStyle(fontSize: Tx.sm, fontWeight: FontWeight.w700, color: acc)),
                      ]),
                    ),
                  ),
                ]),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                child: Container(
                  key: const Key('sizesummary'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: badF == 'sizestock' ? const Color(0xFF8E0B21) : line, width: 1)),
                  child: Column(children: [
                    for (var i = 0; i < sizeOrder().length; i++) ...[
                      if (i > 0) const Divider(height: 1, thickness: 1, color: line, indent: 44),
                      sizeLine(sizeOrder()[i]),
                    ],
                  ]),
                ),
              ),
              if (badF == 'sizestock')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(children: [
                    const Icon(Icons.error_outline, size: 18, color: Color(0xFF8E0B21)),
                    const SizedBox(width: 6),
                    Expanded(child: Text(t('spsizeerr'), style: const TextStyle(fontSize: Tx.sm, fontWeight: FontWeight.w600, color: Color(0xFF8E0B21), height: 1.35))),
                  ]),
                ),
            ],
            const SizedBox(height: 16),
            Card1(
              pad: 6,
              child: SwitchListTile(
                value: soldOut,
                onChanged: (v) { HapticFeedback.selectionClick(); setState(() {
                  soldOut = v;
                  if (v) { sizeStock = null; badF = null; } // Sold out turns per-size tracking off
                  mark();
                }); },
                title: Text(
                  t('soldout'),
                  style: const TextStyle(
                    fontSize: Tx.h3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                activeThumbColor: Colors.white,
                activeTrackColor: acc,
              ),
            ),
            if (pid != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    foregroundColor: ink,
                    side: const BorderSide(color: line),
                  ),
                  onPressed: () async {
                    final ok = await Navigator.of(context).push<Object>(
                      MaterialPageRoute(
                        builder: (_) =>
                            ProductEdit(widget.shop, widget.product, copy: true),
                      ),
                    );
                    if (ok != null && context.mounted) {
                      Navigator.pop(context, ok);
                    }
                  },
                  icon: const Icon(Icons.copy_outlined),
                  label: Text(t('dup'), style: TxStyles.h3),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class SizeStockSheet extends StatefulWidget {
  final List<String> order;
  final Map<String, int> initial;
  final bool canSingle;
  const SizeStockSheet({super.key, required this.order, required this.initial, required this.canSingle});

  @override
  State<SizeStockSheet> createState() => _SizeStockSheetState();
}

class _SizeStockSheetState extends State<SizeStockSheet> {
  late final Map<String, int> local = Map.of(widget.initial);
  // Blank means 0 (Sold out): a size with no stock opens with an empty field so he can type a fresh count without deleting a forced 0 first.
  late final Map<String, TextEditingController> ctrls = {for (final sz in widget.order) sz: TextEditingController(text: (local[sz] ?? 0) > 0 ? '${local[sz]}' : '')};
  String? err;

  void step(String sz, int d) {
    final v = (local[sz] ?? 0) + d;
    if (v < 0 || v > 100000) return;
    ctrls[sz]!.value = TextEditingValue(text: '$v', selection: TextSelection.collapsed(offset: '$v'.length));
    setState(() {
      local[sz] = v;
      if (local.values.any((x) => x > 0)) err = null;
    });
  }

  void type(String sz, String v) {
    final p = (int.tryParse(v) ?? 0).clamp(0, 100000);
    // Keep the field exactly what he typed except leading zeros: "05" settles to "5", empty stays empty (never forced back to "0").
    final norm = v.isEmpty ? '' : '$p';
    if (norm != v) ctrls[sz]!.value = TextEditingValue(text: norm, selection: TextSelection.collapsed(offset: norm.length));
    setState(() {
      local[sz] = p;
      if (local.values.any((x) => x > 0)) err = null;
    });
  }

  @override
  void dispose() {
    for (final c in ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget sheetRow(String sz, int n, bool bad, void Function(String sz, int d) step, TextEditingController ctrl, void Function(String sz, String v) type) {
    Widget btn(IconData ic, int d, String k) => Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: Key(k),
        borderRadius: BorderRadius.circular(8),
        onTap: () => step(sz, d),
        child: Container(
          width: 44, height: 44,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: line, width: 1)),
          child: Icon(ic, size: 22, color: ink),
        ),
      ),
    );
    return Container(
      key: Key('sheetrow_$sz'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: bad ? const Color(0xFF8E0B21) : line, width: 1)),
      child: Row(children: [
        Container(
          width: 44, height: 44,
          decoration: BoxDecoration(color: acc.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
          alignment: Alignment.center,
          child: Text(sz, style: TxStyles.h3.copyWith(color: acc)),
        ),
        const Spacer(),
        if (n == 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: const Color(0xFFF1F1F1), borderRadius: BorderRadius.circular(16)),
            child: Text(t('soldout'), style: const TextStyle(fontSize: Tx.sm, fontWeight: FontWeight.w700, color: acc)),
          )
        else
          Text(t('instock').replaceFirst('{n}', '$n'), style: const TextStyle(fontSize: Tx.body, fontWeight: FontWeight.w600, color: mut)),
        const SizedBox(width: 10),
        btn(Icons.remove, -1, 'szminus_$sz'),
        SizedBox(
          width: 64,
          child: TextField(
            key: Key('sznum_$sz'),
            controller: ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            textAlign: TextAlign.center,
            style: TxStyles.h2.copyWith(color: ink),
            decoration: InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 6), border: InputBorder.none, hintText: '0', hintStyle: TxStyles.h2.copyWith(color: line)),
            onChanged: (v) => type(sz, v),
          ),
        ),
        btn(Icons.add, 1, 'szplus_$sz'),
      ]),
    );
  }


  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 16),
              Text(t('stockpersize'), style: const TextStyle(fontSize: Tx.dlg, fontWeight: FontWeight.w700, color: ink)),
              const SizedBox(height: 4),
              Text(t('spsizehint'), style: const TextStyle(color: mut, fontSize: Tx.body, height: 1.4)),
              const SizedBox(height: 16),
              for (final sz in widget.order) sheetRow(sz, local[sz] ?? 0, err != null, step, ctrls[sz]!, type),
              if (err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    const Icon(Icons.error_outline, size: 18, color: Color(0xFF8E0B21)),
                    const SizedBox(width: 6),
                    Expanded(child: Text(t('spsizeerr'), style: const TextStyle(fontSize: Tx.sm, fontWeight: FontWeight.w600, color: Color(0xFF8E0B21), height: 1.35))),
                  ]),
                ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('sizesheet_save'),
                style: FilledButton.styleFrom(backgroundColor: acc, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () {
                  Navigator.pop(context, Map<String, int>.from(local));
                },
                child: Text(t('save'), style: TxStyles.h3),
              ),
              if (widget.canSingle) ...[
                const SizedBox(height: 4),
                Center(
                  child: TextButton(
                    key: const Key('size_single'),
                    onPressed: () => Navigator.pop(context, 'single'),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    child: Text(t('singlestock'), style: const TextStyle(fontSize: Tx.sm, fontWeight: FontWeight.w600, color: mut)),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

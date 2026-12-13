import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'dash.dart';
import 'home.dart';
import 'imgcache.dart';
import 'qr.dart';
import 'stockrows.dart';
import 'i18n.dart';
import 'theme.dart';

const swatches = [
  '#B3214F',
  '#1B6B4F',
  '#1F4E9C',
  '#7A3FA0',
  '#C2570C',
  '#17181A',
  '#0E7C86',
  '#9C6B1F',
];

/// Tab 1: the shop link, share buttons, QR and the way into editing the storefront.
class StoreTab extends StatefulWidget {
  const StoreTab(this.shop, {super.key, this.pickRange});
  final Shop shop;

  /// Test hook for the calendar sheet.
  final Future<DateTimeRange?> Function(BuildContext)? pickRange;
  @override
  State<StoreTab> createState() => _StoreTabState();
}

class _StoreTabState extends State<StoreTab> {
  Map? ov, dash, counts;
  List allOrders = [];
  List prods = [];
  String? err;

  // Reloads while this tab is on screen, and at once when a new order arrives.
  final ValueNotifier<int> refresher = ValueNotifier(0);
  void _tick() {
    if (widget.shop.tab == 0) refresher.value++;
  }

  void _order() => refresher.value++;
  void _again() => load(quiet: true);
  @override
  void initState() {
    super.initState();
    final api = widget.shop.api, base = widget.shop.base;
    final d0 = api.peek('$base/lite/dashboard'),
        o0 = api.peek('$base/lite'),
        ord0 = api.peek('$base/lite/orders'),
        p0 = api.peek('$base/lite/products');
    if (d0 is Map) dash = d0;
    if (o0 is Map) {
      ov = o0;
      widget.shop.front = o0['front_url'] as String?;
    }
    if (ord0 is Map) {
      counts = (ord0['counts'] as Map?) ?? {};
      allOrders = (ord0['orders'] as List?) ?? [];
    }
    if (p0 is Map) prods = (p0['products'] as List?) ?? [];
    load();
    refresher.addListener(_again);
    widget.shop.tick.addListener(_tick);
    widget.shop.orderPing.addListener(_order);
  }

  @override
  void dispose() {
    widget.shop.tick.removeListener(_tick);
    widget.shop.orderPing.removeListener(_order);
    refresher.removeListener(_again);
    refresher.dispose();
    super.dispose();
  }

  // All four reads start together (they used to run one after another), each fills its part of the screen when it lands.
  Future<void> load({bool quiet = false}) async {
    final api = widget.shop.api, base = widget.shop.base;
    final others = <Future<void>>[
      api
          .call('GET', '$base/lite/dashboard')
          .then((d) {
            if (mounted) setState(() => dash = d as Map);
          })
          .catchError((_) {}),
      api
          .call('GET', '$base/lite/orders')
          .then((o) {
            if (mounted) {
              setState(() {
                counts = ((o as Map)['counts'] as Map?) ?? {};
                allOrders = (o['orders'] as List?) ?? [];
              });
            }
          })
          .catchError((_) {}),
      api
          .call('GET', '$base/lite/products')
          .then((pr) {
            if (mounted) {
              setState(() => prods = ((pr as Map)['products'] as List?) ?? []);
            }
          })
          .catchError((_) {}),
    ];
    try {
      final j = await api.call('GET', '$base/lite') as Map;
      if (mounted) {
        setState(() {
          ov = j;
          widget.shop.front = j['front_url'] as String?;
          final pl = j['plan'];
          if (pl is Map) {
            widget.shop.locked.value = pl['locked'] == true;
            widget.shop.planNudge = pl['nudge'] == true;
            widget.shop.subscribeAvailable = pl['subscribe'] == true;
            widget.shop.needsSetup.value = pl['needs_setup'] == true;
            widget.shop.planState = '${pl['state'] ?? ''}';
            final dl = pl['days_left'];
            widget.shop.planDaysLeft = dl is num ? dl.toInt() : 0;
            widget.shop.planRenewsAt = '${pl['renews_at'] ?? ''}';
            widget.shop.planCancelPending = pl['cancel_at_period_end'] == true;
            widget.shop.planCheckoutUrl = '${pl['checkout_url'] ?? ''}';
            widget.shop.planTestMode = '${pl['gateway'] ?? ''}'.endsWith(
              ':test',
            );
            final rc = pl['receipts'];
            widget.shop.planReceipts = rc is List ? rc : const [];
            final pp = pl['price_paise'];
            if (pp is num) widget.shop.priceRupees = (pp / 100).round();
          }
          final st = j['store'];
          if (st is Map && '${st['slug'] ?? ''}'.isNotEmpty)
            widget.shop.slug = '${st['slug']}';
          err = null;
        });
      }
    } catch (e) {
      if (mounted && !quiet) setState(() => err = errText(e));
    }
    await Future.wait(others);
  }

  Future<void> shareWa() async {
    // Tapping Share is the action itself: the server remembers it and the checklist clears on the next reload.
    () async {
      try {
        await widget.shop.api.call('POST', '${widget.shop.base}/lite/shared');
      } catch (_) {}
    }();
    final nm = widget.shop.name.isEmpty ? 'Our shop' : widget.shop.name;
    final msg =
        '$nm is now online.\n\nSee our collection and order here:\n${widget.shop.url}';
    await openExternal(
      context,
      Uri.parse('https://wa.me/?text=${Uri.encodeComponent(msg)}'),
    );
  }

  /// One tap from the page, then the three ways to share, in the order a seller
  /// needs them: the QR code for a counter, the link to paste, WhatsApp to send.
  void shareSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(kRadiusSheet)),
      ),
      builder: (c) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9D9D3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Text(
                'Share your store',
                style: TextStyle(fontSize: Tx.h2, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              Big(
                'Show QR code',
                () {
                  Navigator.pop(c);
                  showQrSheet(
                    context,
                    name: widget.shop.name.isNotEmpty
                        ? widget.shop.name
                        : 'Our shop',
                    url: widget.shop.url,
                    logo: null,
                  );
                },
                color: ink,
                icon: Icons.qr_code_2,
              ),
              const SizedBox(height: 8),
              Big(
                t('copy'),
                () async {
                  await Clipboard.setData(ClipboardData(text: widget.shop.url));
                  if (c.mounted) Navigator.pop(c);
                  if (!mounted) return;
                  toast(context, t('copied'));
                },
                color: Colors.white,
                border: true,
                icon: Icons.copy_outlined,
              ),
              const SizedBox(height: 8),
              Big(
                'Send on WhatsApp',
                () {
                  Navigator.pop(c);
                  shareWa();
                },
                color: Colors.white,
                border: true,
                icon: Icons.send_outlined,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> edit() async {
    final r = await Navigator.of(context)
        .push<Object>(MaterialPageRoute(builder: (_) => EditLook(widget.shop)));
    if (r is Future<bool>) await r;
    if (mounted) load();
  }

  @override
  Widget build(BuildContext context) {
    final plan = ov?['plan'] as Map?;
    final store = ov?['store'] as Map?;
    // bell: orders waiting for the owner, plus orders the buyer has just confirmed (not shipped yet)
    final bell = [
      for (final o in allOrders)
        if ((o as Map)['status'] == 'new') o,
      for (final o in allOrders)
        if ((o as Map)['status'] == 'preparing' &&
            o['confirmed_by'] == 'customer')
          o,
    ];
    final newCount = bell.length;
    int cnt(String k) => ((counts?[k]) as num?)?.toInt() ?? 0;
    final nShip = cnt('preparing') + cnt('ready');
    final todo = {
      for (final c in ((dash?['checklist'] as List?) ?? []))
        (c as Map)['key']: c,
    };
    // The brand action names only the piece still missing; on a server without the flags it asks for both.
    final brand = todo['brand'];
    final brandTitle =
        brand == null || (brand['logo'] != true && brand['cover'] != true)
        ? 'Add your logo and cover'
        : brand['logo'] != true
        ? 'Add your logo'
        : brand['slideshow'] == true
        ? 'Add slideshow photos'
        : 'Add your cover photo';
    final brandSub =
        brand == null || (brand['logo'] != true && brand['cover'] != true)
        ? 'Make the shop look yours'
        : brand['logo'] != true
        ? 'It sits next to your shop name'
        : brand['slideshow'] == true
        ? 'Two photos make the slideshow live'
        : 'The big photo on top of your shop';
    // One calm row whenever anything is out of stock (whole product or any size).
    // It opens Products on the Out of stock tab; the count matches the tab exactly.
    Widget? stockExtra() {
      final outs = outIssues(prods);
      if (outs.isEmpty) return null;
      return InkWell(
        key: const Key('stock_more'),
        onTap: () {
          widget.shop.stockFocus.value = true;
          widget.shop.openTab(1);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.remove_shopping_cart_outlined,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('outofstockaction'),
                      style: const TextStyle(
                        fontSize: Tx.h3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      t('outofstocksub'),
                      style: const TextStyle(fontSize: Tx.body, color: mut),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${outs.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: Tx.sm,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: mut),
            ],
          ),
        ),
      );
    }

    // Share, link and QR only make sense once the shop has something to show.
    final hasProd = prods.isNotEmpty || todo['products']?['done'] == true;
    final actions = <(IconData, String, String, VoidCallback)>[
      if (nShip > 0)
        (
          Icons.local_shipping_outlined,
          'Ship $nShip confirmed ${nShip == 1 ? 'order' : 'orders'}',
          'Pack and mark as shipped',
          () {
            widget.shop.focusGroup.value = 'confirmed';
            widget.shop.openTab(2);
          },
        ),
      if (todo['products']?['done'] == false)
        (
          Icons.add_photo_alternate_outlined,
          'Add your first product',
          'Your shop is empty',
          () => widget.shop.openTab(1),
        ),
      if (todo['brand']?['done'] == false)
        (Icons.palette_outlined, brandTitle, brandSub, edit),
      if (hasProd && todo['share']?['done'] == false)
        (
          Icons.send_outlined,
          'Share your shop link',
          'Your first order starts here',
          shareWa,
        ),
    ];
    return RefreshIndicator(
      color: ink,
      onRefresh: () async {
        widget.shop.tick.value++;
        await load();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // Clear the floating nav pill: the last card must scroll out from under it.
        padding: const EdgeInsets.only(bottom: 104),
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 18),
            padding: const EdgeInsets.fromLTRB(20, 22, 14, 24),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF1F1F1), Color(0xFFFFFFFF)],
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF3A3A37), Color(0xFF141413)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  clipBehavior: Clip.antiAlias,
                  alignment: Alignment.center,
                  child: store?['logo_url'] != null
                      ? Image.network(
                          filterQuality: FilterQuality.high,
                          frameBuilder: fadeFrame,
                          gaplessPlayback: true,
                          '${store!['logo_url']}',
                          cacheWidth: 240,
                          fit: BoxFit.cover,
                          width: 58,
                          height: 58,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.storefront, color: Colors.white),
                        )
                      : Text(
                          ('${widget.shop.name.isNotEmpty ? widget.shop.name : store?['name'] ?? ''}'
                                      .trim()
                                      .isEmpty
                                  ? 'S'
                                  : '${widget.shop.name.isNotEmpty ? widget.shop.name : store?['name'] ?? ''}'
                                        .trim()
                                        .characters
                                        .first)
                              .toUpperCase(),
                          style: const TextStyle(
                            fontSize: Tx.h1,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${widget.shop.name.isNotEmpty ? widget.shop.name : store?['name'] ?? ''}',
                        style: TxStyles.h1.copyWith(color: ink),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        DateTime.now().hour < 12
                            ? 'Good morning'
                            : DateTime.now().hour < 17
                            ? 'Good afternoon'
                            : 'Good evening',
                        style: const TextStyle(
                          color: Color(0xFF616161),
                          fontSize: Tx.sm,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                // The painted circle is still 42 dp with the same colour; the tap target is
                // Material's padded one, which reaches past the circle without drawing anything.
                // The header row is 58 dp tall because of the avatar, so nothing moves.
                IconButton(
                  key: const Key('bell'),
                  onPressed: () => showAlerts(context, bell, (id) {
                    widget.shop.focusOrder.value = id;
                    widget.shop.openTab(2);
                  }),
                  style: IconButton.styleFrom(
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  // The circle is drawn by this Container at exactly 42 dp, as it was before; the
                  // button's padded tap target is 48 dp and reaches past it without drawing anything.
                  icon: Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(color: Color(0x40FFFFFF), shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Badge(
                      isLabelVisible: newCount > 0,
                      label: Text('$newCount'),
                      child: const Icon(
                        Icons.notifications_none_outlined,
                        size: 26,
                        color: Color(0xFF303030),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (err != null) Card1(child: Text(err!)),
                // Day 20 is a nudge, not a lock: the shop, its products and its orders stay open and
                // the seller is asked to pick a plan. No price here - the price belongs on the plan card.
                if (plan != null && plan['state'] == 'expired')
                  Card1(
                    key: const Key('plan_nudge'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.timer_outlined, color: Color(0xFF8E0B21)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Your 20 free days are over',
                                style: const TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Your shop is still open and your products and orders are safe. Choose a plan to keep it running.',
                          style: TextStyle(fontSize: Tx.body, height: 1.4, color: mut),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 44,
                          child: FilledButton(
                            key: const Key('plan_nudge_btn'),
                            style: FilledButton.styleFrom(
                              backgroundColor: ink,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () => widget.shop.openTab(3),
                            child: const Text('See plans', style: TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (dash == null && err == null)
                  // Holds the Sales card's place on first load, so the buttons below do not jump down when the numbers arrive.
                  // The placeholder wears the card's own shape, so the wait reads as "loading the numbers"
                  // rather than as a broken banner sitting where something should have been.
                  SkeletonScope(
                    child: Container(
                      key: const Key('sales_skeleton'),
                      height: 263,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF303030),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          skelBar(64, 10),
                          const SizedBox(height: 16),
                          skelBar(148, 34, radius: 8),
                          const SizedBox(height: 12),
                          skelBar(104, 12),
                          const Spacer(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              for (var i = 0; i < 7; i++)
                                skelBar(24, 26, radius: 6),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (dash == null && err == null)
                  // The action rows arrive with the dashboard, and without a placeholder the whole
                  // page jumped up and down when they landed. Same label, card and row heights as the real list.
                  SkeletonScope(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                            child: Container(
                              width: 132,
                              height: 20,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE3E3E3),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: line),
                            ),
                            child: Column(
                              children: [
                                for (var i = 0; i < 2; i++) ...[
                                  if (i > 0)
                                    const Divider(
                                      height: 1,
                                      color: line,
                                      indent: 74,
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 46,
                                          height: 46,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFE3E3E3),
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                width: 190,
                                                height: 15,
                                                decoration: BoxDecoration(
                                                  color: const Color(
                                                    0xFFE3E3E3,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Container(
                                                width: 130,
                                                height: 12,
                                                decoration: BoxDecoration(
                                                  color: const Color(
                                                    0xFFE3E3E3,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (dash != null) ...[
                  SalesCard(
                    (from, to) async => await widget.shop.api.call(
                      'GET',
                      '${widget.shop.base}/lite/sales?from=$from&to=$to',
                    ) as Map,
                    pickRange: widget.pickRange,
                    refresh: refresher,
                  ),
                ],
                if (dash != null && counts != null)
                  ActionList(
                    actions,
                    extra: stockExtra(),
                    extraCount: outIssues(prods).isEmpty ? 0 : 1,
                  ),
                // One way to share, in one row: the page reads numbers, then what needs
                // doing, then this. Copy link and the QR code sit one tap inside it.
                if (hasProd)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ActionRow(
                      Icons.ios_share,
                      'Share your store',
                      'QR code, link or WhatsApp',
                      shareSheet,
                    ),
                  ),
                QuickActions([
                  if (hasProd)
                    (
                      Icons.storefront_outlined,
                      'See my store',
                      () => openExternal(context, Uri.parse(widget.shop.url)),
                    ),
                  (Icons.palette_outlined, 'Edit look', edit),
                ]),
                if (dash != null)
                  TopSellers(
                    (dash!['top_products'] as List?) ?? [],
                    prods,
                    orders: (dash!['counted_orders'] as num?)?.toInt() ?? 0,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A rounded bar standing in for text or a chart mark inside a dark card skeleton.
Widget skelBar(double w, double h, {double radius = 4}) => Container(
  width: w,
  height: h,
  decoration: BoxDecoration(
    color: const Color(0x2EFFFFFF),
    borderRadius: BorderRadius.circular(radius),
  ),
);

/// Logo, cover, colour, tagline and about text. One screen, one Save button.
class EditLook extends StatefulWidget {
  const EditLook(this.shop, {super.key});
  final Shop shop;
  @override
  State<EditLook> createState() => _EditLookState();
}

class _EditLookState extends State<EditLook> {
  final tag = TextEditingController(),
      about = TextEditingController(),
      insta = TextEditingController(),
      addr = TextEditingController(),
      ret = TextEditingController();
  Map? s;
  String color = '#B3214F';
  bool busy = false;
  // First frame: the settings call has not answered yet. Without this the form paints
  // blank fields with a default colour, which looks like the shop's data was wiped.
  bool loading = true;
  String? loadErr;
  bool _dirty = false, _hooked = false; // _dirty: text/colour changed since the last save (logo, cover and slides save instantly)
  void mark() {
    if (!_dirty) setState(() => _dirty = true);
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final j = await widget.shop.api.call(
        'GET',
        '${widget.shop.base}/lite/settings',
      ) as Map;
      if (!mounted) return;
      setState(() {
        s = j;
        loading = false;
        loadErr = null;
        color = '${j['brand_color'] ?? '#1B6B4F'}'.toUpperCase();
        if (tag.text.isEmpty) tag.text = '${j['tagline'] ?? ''}';
        if (about.text.isEmpty) about.text = '${j['about'] ?? ''}';
        if (insta.text.isEmpty) insta.text = '${j['instagram'] ?? ''}';
        if (addr.text.isEmpty) addr.text = '${j['address'] ?? ''}';
        if (!_hooked) {
          _hooked = true;
          for (final c in [tag, about, insta, addr]) {
            c.addListener(mark);
          }
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          loadErr = errText(e);
        });
      }
    }
    unawaited(_warmSlides());
  }

  // Cover photos already on this phone paint at once, before the network answers.
  Future<void> _warmSlides() async {
    final list = slides;
    final extra = [
      for (final k in ['hero_url', 'logo_url'])
        if (('${s?[k] ?? ''}').isNotEmpty &&
            !('${s?[k] ?? ''}').startsWith('data:'))
          '${s?[k]}',
    ];
    if (list.isEmpty && extra.isEmpty) return;
    final had = photoMem.length;
    await warmPhotos([...list, ...extra]);
    // Only repaint when something new arrived, so a screen with nothing cached looks exactly as before.
    if (mounted && photoMem.length != had) setState(() {});
  }

  Future<void> pick(String kind) async {
    try {
      final f = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: kind == 'hero' ? 1200 : 512,
        imageQuality: kind == 'hero' ? 70 : 72,
      );
      if (f == null) return;
      final bytes = await f.readAsBytes();
      if (!mounted) return;
      // Instant: the new picture shows at once, the upload runs behind it. A failure puts the old picture back with a message.
      final key = kind == 'logo' ? 'logo_url' : 'hero_url';
      final old = s?[key];
      setLocal(
        (m) => m[key] = Uri.dataFromBytes(
          bytes,
          mimeType: 'image/jpeg',
        ).toString(),
      );
      try {
        await widget.shop.api.upload(
          '${widget.shop.base}/brand-image?kind=$kind',
          bytes,
        );
      } catch (e) {
        if (mounted) {
          setLocal((m) => m[key] = old);
          toast(context, errText(e));
        }
        return;
      }
      widget.shop.api.forgetCache();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  List<String> get slides =>
      ((s?['slides'] as List?) ?? const []).map((e) => '$e').toList();

  // Slideshow actions are instant on screen: the change shows at once, the server call runs behind it,
  // and the screen goes back to the old state with a clear message if the server says no. No full reload.
  Uint8List?
  pendingSlide; // a photo being uploaded: shown at once with a spinner
  bool slideOp = false; // one slideshow action at a time, so indexes cannot shift under a running call

  void setLocal(void Function(Map<String, dynamic>) f) {
    final m = Map<String, dynamic>.from(s ?? {});
    f(m);
    setState(() => s = m);
  }

  Future<void> addSlide() async {
    if (slideOp || slides.length >= 4) return;
    final room = 4 - slides.length;
    try {
      // Cover photos go in together: the gallery opens in multi-select and stops at four in total.
      final files = await ImagePicker().pickMultiImage(
        maxWidth: 1200,
        imageQuality: 72,
        limit: room,
      );
      if (files.isEmpty) return;
      setState(() => slideOp = true);
      for (final f in files.take(room)) {
        final bytes = await f.readAsBytes();
        if (!mounted) return;
        setState(() => pendingSlide = bytes);
        final r = await widget.shop.api.upload(
          '${widget.shop.base}/slides',
          bytes,
        ) as Map;
        // Keep the photo on the phone so this screen paints it at once next time.
        final kept = [for (final u in (r['slides'] as List)) '$u'];
        if (kept.isNotEmpty) unawaited(rememberPhoto(kept.last, bytes));
        if (mounted) {
          setLocal(
            (m) => m['slides'] = List<dynamic>.from(r['slides'] as List),
          );
        }
      }
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) {
      setState(() {
        slideOp = false;
        pendingSlide = null;
      });
    }
  }

  Future<void> removeSlide(int i) async {
    if (slideOp) return;
    final before = List<dynamic>.from((s?['slides'] as List?) ?? const []);
    if (i >= before.length) return;
    setState(() => slideOp = true);
    setLocal((m) => m['slides'] = [...before]..removeAt(i));
    try {
      final r = await widget.shop.api.call(
        'DELETE',
        '${widget.shop.base}/slides?i=$i',
      ) as Map;
      if (mounted) {
        setLocal((m) => m['slides'] = List<dynamic>.from(r['slides'] as List));
      }
    } catch (e) {
      if (mounted) {
        setLocal((m) => m['slides'] = before);
        toast(context, errText(e));
      }
    }
    if (mounted) setState(() => slideOp = false);
  }

  Future<void> setSlideshow(bool v) async {
    if (slideOp) return;
    final was = s?['slideshow'] == true;
    setState(() => slideOp = true);
    setLocal((m) => m['slideshow'] = v);
    try {
      await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/settings', {
        'slideshow': v,
      });
    } catch (e) {
      if (mounted) {
        setLocal((m) => m['slideshow'] = was);
        toast(context, errText(e));
      }
    }
    if (mounted) setState(() => slideOp = false);
  }

  Widget slideshowCard() {
    final list = slides, on = s?['slideshow'] == true, n = list.length;
    Widget slot(int i) {
      if (i == n && pendingSlide != null) {
        return AspectRatio(
          aspectRatio: 1,
          child: Container(
            key: const Key('slide_pending'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: const Color(0xFFF1F1F1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: 0.55,
                  child: Image.memory(
                    filterQuality: FilterQuality.high,
                    pendingSlide!,
                    fit: BoxFit.cover,
                  ),
                ),
                const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }
      if (i < n) {
        // Slideshow off: the saved photos stay visible but greyed, and the X goes away - managing photos needs Slideshow on.
        return AspectRatio(
          aspectRatio: 1,
          child: Container(
            key: Key('slide_$i'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: const Color(0xFFF1F1F1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: on ? 1 : 0.45,
                  child: list[i].startsWith('data:')
                      ? Image.memory(
                          filterQuality: FilterQuality.high,
                          UriData.parse(list[i]).contentAsBytes(),
                          fit: BoxFit.cover,
                        )
                      : photoImage(
                          list[i],
                          cacheWidth: 480,
                          fit: BoxFit.cover,
                          frameBuilder: fadeFrame,
                          errorColor: mut,
                        ),
                ),
                if (on)
                  Positioned(
                    top: 5,
                    right: 5,
                    child: GestureDetector(
                      key: Key('slide_x_$i'),
                      onTap: slideOp ? null : () => removeSlide(i),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: ink.withValues(alpha: 0.62),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      }
      final need = on && i < 2; // the first 2 photos are required once Slideshow is on: the empty slot itself is marked red
      const soft = Color(0xFF8E0B21);
      Widget box({required bool tappable}) => AspectRatio(
        aspectRatio: 1,
        child: GestureDetector(
          key: tappable ? const Key('slide_add') : Key('slide_empty_$i'),
          onTap: (!tappable || slideOp) ? null : addSlide,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: need
                  ? const Color(0xFFFED9DF)
                  : (tappable
                        ? const Color(0xFFF1F1F1)
                        : const Color(0xFFF3F3F3)),
              border: need
                  ? Border.all(color: soft.withValues(alpha: 0.95), width: 1.5)
                  : (tappable ? Border.all(color: acc, width: 1.5) : null),
            ),
            child: tappable
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_circle_outlined,
                        color: need ? soft : acc,
                        size: 28,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Add',
                        style: TextStyle(
                          color: need ? soft : ink,
                          fontSize: Tx.cap,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  )
                : null,
          ),
        ),
      );
      return box(tappable: i == n);
    }

    return Card1(
      pad: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: Color(0xFFF3F3F3),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.view_carousel_outlined,
                  size: 20,
                  color: ink,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('slideshow'),
                      style: const TextStyle(
                        fontSize: Tx.h3,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      !on ? t('ss_off') : (n < 2 ? t('ss_need') : t('ss_on')),
                      style: const TextStyle(fontSize: Tx.sm, color: mut),
                    ),
                  ],
                ),
              ),
              Switch(
                key: const Key('slideshow_switch'),
                value: on,
                onChanged: slideOp ? null : tapped(setSlideshow),
                activeThumbColor: Colors.white,
                activeTrackColor: ink,
                inactiveThumbColor: Colors.white,
                inactiveTrackColor: const Color(0xFFCCCCCC),
                trackOutlineColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
              ),
            ],
          ),
          // Slideshow off: the photo tiles hide completely (photos stay saved and return when it is on). On: 4 slots, the missing required ones are outlined red.
          if (on) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                for (var i = 0; i < (on ? 4 : n); i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: slot(i)),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '$n of 4 photos',
              key: const Key('slide_count'),
              style: const TextStyle(
                fontSize: Tx.sm,
                color: mut,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> save() async {
    // Close at once; the server saves in the background. A failure shows a Retry that sends the same values again.
    final shop = widget.shop;
    final sm = ScaffoldMessenger.of(context);
    final msg = t('saved');
    final body = {
      'brand_color': color,
      'tagline': tag.text.trim(),
      'about': about.text.trim(),
      'instagram': insta.text.trim(),
      'address': addr.text.trim(),
    };
    Future<bool> send() async {
      try {
        await shop.api.call('PATCH', '${shop.base}/lite/settings', body);
        return true;
      } catch (e) {
        sm
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(errText(e)),
              duration: const Duration(seconds: 10),
              action: SnackBarAction(
                label: t('retry'),
                onPressed: () {
                  send();
                },
              ),
            ),
          );
        return false;
      }
    }

    setState(() => _dirty = false); // the guard must let this pop through
    toast(context, msg);
    Navigator.pop(context, send());
  }

  Widget label(String x) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8, top: 18),
    child: Text(
      x,
      style: const TextStyle(color: mut, fontSize: Tx.body),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final logo = s?['logo_url'] as String?, hero = s?['hero_url'] as String?;
    // Slideshow and cover are mutually exclusive: while Slideshow is on the cover box goes away at once
    // (saved cover and photos are kept; toggling back brings them back).
    final ssOn = s?['slideshow'] == true;
    Widget pickBox(
      String text,
      String? url,
      String kind, {
      double h = 96,
      double? w,
    }) => UploadCard(
      label: kind == 'logo' ? 'Upload logo' : 'Upload cover photo',
      hint: kind == 'logo' ? '' : 'Wide photo, shown at the top of your shop',
      height: h,
      width: w,
      compact: kind == 'logo',
      onTap: busy ? null : () => pick(kind),
      preview: url == null
          ? null
          : (url.startsWith('data:')
                ? Image.memory(
                    filterQuality: FilterQuality.high,
                    UriData.parse(url).contentAsBytes(),
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                  )
                : photoImage(
                    url,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    frameBuilder: fadeFrame,
                  )),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(t('editshop')),
        actions: [if (_dirty) unsavedChip],
      ),
      body: loading
          ? const SkeletonGroups(groups: [1, 3, 3])
          : loadErr != null
          ? ErrorState(
              label: t('retry'),
              onRetry: () {
                setState(() {
                  loading = true;
                  loadErr = null;
                });
                load();
              },
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
              children: [
                label(t('logo')),
                Align(
                  alignment: Alignment.centerLeft,
                  child: pickBox(t('logo'), logo, 'logo', w: 96),
                ),
                if (!ssOn) ...[
                  label(t('cover')),
                  pickBox(t('cover'), hero, 'hero', h: 180),
                ],
                SizedBox(height: ssOn ? 18 : 16),
                slideshowCard(),
                if (ssOn)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 4),
                    child: Text(
                      t('ss_cover_off'),
                      key: const Key('cover_off_note'),
                      style: const TextStyle(fontSize: Tx.sm, color: mut),
                    ),
                  ),
                label(t('colour')),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final h in swatches)
                      GestureDetector(
                        onTap: () => setState(() {
                          color = h;
                          mark();
                        }),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: hexColor(h),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: color == h ? ink : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: color == h
                              ? const Icon(Icons.check, color: Colors.white)
                              : null,
                        ),
                      ),
                  ],
                ),
                label(t('tagline')),
                TextField(
                  controller: tag,
                  maxLength: 120,
                  style: const TextStyle(fontSize: Tx.h3),
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => null,
                ),
                label(t('about')),
                TextField(
                  controller: about,
                  maxLines: 4,
                  maxLength: 400,
                  style: const TextStyle(fontSize: Tx.h3),
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => null,
                ),
                label(t('address')),
                TextField(
                  key: const Key('f_addr'),
                  controller: addr,
                  maxLines: 2,
                  maxLength: 200,
                  style: const TextStyle(fontSize: Tx.h3),
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => null,
                ),
                label(t('insta')),
                TextField(
                  key: const Key('f_insta'),
                  controller: insta,
                  maxLength: 120,
                  keyboardType: TextInputType.url,
                  style: const TextStyle(fontSize: Tx.h3),

                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => null,
                ),
                const SizedBox(height: 24),
                Big(t('save'), save, busy: busy),
              ],
            ),
    );
  }
}

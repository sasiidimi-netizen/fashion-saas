import 'package:flutter/foundation.dart' show ValueListenable;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'fixture.dart';
import 'onboarding.dart';
import 'i18n.dart';
import 'orders.dart';
import 'push.dart';
import 'products.dart';
import 'settings.dart';
import 'store.dart';
import 'lucide_nav.dart';
import 'theme.dart';
import 'desktop/desk.dart';
import 'updater_web.dart' if (dart.library.io) 'updater.dart';
import 'planlock.dart';

bool updateShown = false;

/// Asks the server for the newest and the minimum supported build. A newer build gives a dismissible prompt; a build below the minimum must update.
/// With [manual] it always answers: the box, or "latest version" / "could not check".
Future<String?> checkForUpdate(
  BuildContext context,
  Api api, {
  bool manual = false,
}) async {
  if (updateShown && !manual) return null;
  try {
    final r = await api.call('GET', '/v1/app/version');
    if (r is! Map) return manual ? 'Could not check right now.' : null;
    final latest = (r['latest_code'] as num?)?.toInt() ?? 0;
    final min = (r['min_code'] as num?)?.toInt() ?? 0;
    final url = Uri.tryParse('${r['url'] ?? ''}');
    if (url == null || !context.mounted) return null;
    // A missing or zero code is a server with nothing to say, not a reason to nag the seller.
    if (latest <= 0) return manual ? 'Could not check right now.' : null;
    final force = buildCode < min;
    // This build is at least as new as the release on offer: never prompt it towards its own version.
    if (!force && buildCode >= latest)
      return manual ? 'You have the latest version.' : null;
    updateShown = true;
    final apk = Uri.tryParse('${r['apk_url'] ?? ''}');
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UpdateDialog(
        UpdateInfo(
          page: url,
          apk: apk != null && apk.scheme == 'https' ? apk : null,
          sha256: '${r['apk_sha256'] ?? ''}',
          name: '${r['latest_name'] ?? ''}',
          force: force,
        ),
      ),
    );
    return null;
  } catch (_) {
    return manual
        ? 'Could not check. Try again when online.'
        : null; // no network: the automatic check stays silent
  }
}

/// Everything the four tabs share about the signed-in shop.
class Shop {
  Shop(this.api, this.id, this.slug, [this.name = '']);
  final Api api;
  final String id;

  /// The worker address name. It changes when the shop is renamed.
  String slug;

  /// The shop name as the seller last saved it. Rename updates it so every screen and message uses the new one.
  String name;
  String get base => '/v1/stores/$id';

  /// The shop's own surge.sh address once it exists; until then the worker link.
  String? front;
  // The preview serves its own storefront at /s/<slug> on whatever host it is opened from, so a tap on
  // "See my store" lands on a page that exists instead of the live workers host.
  String get url => (front != null && front!.isNotEmpty)
      ? front!
      : (kFixture ? '${Uri.base.origin}/s/$slug' : '${api.base}/s/$slug');

  /// The tab on screen (0 store, 1 products, 2 orders, 3 settings). Hidden tabs skip their timed reload.
  int tab = 0;
  final ValueNotifier<int> orderBadge = ValueNotifier(0);

  /// Bumped when a push arrives while the app is open, so the Orders tab reloads.
  final ValueNotifier<int> orderPing = ValueNotifier(0);

  /// Asks the tab bar to open a tab (0 store, 1 products, 2 orders, 3 settings).
  /// Bumped every ~20 s while the app is open, and when it comes back to the front. Every tab reloads on it.
  final ValueNotifier<int> tick = ValueNotifier(0);

  /// Opens a tab from anywhere. A counter, not a value: asking twice for the same tab has to fire
  /// twice, because a notifier that is handed the value it already holds notifies nobody. That
  /// latch is what left the bell rows and the action cards dead under his finger while the screen
  /// looked perfectly healthy.
  final ValueNotifier<int> tabRequest = ValueNotifier(0);
  int tabWanted = -1;
  void openTab(int t) {
    tabWanted = t;
    tabRequest.value = tabRequest.value + 1;
  }

  /// True when plans are switched on and this shop has no plan left. Store, Products and Orders show the lock screen.
  final ValueNotifier<bool> locked = ValueNotifier(false);

  /// Monthly price in rupees, from the server.
  int? priceRupees;

  /// True when the platform has a payment gateway configured (test or live).
  bool subscribeAvailable = false;

  /// Plan billing state from the server: pending (no mandate yet), trial, active, past_due, expired.
  String planState = '';

  /// The 20 free days are over: the shop stays open and the seller is asked to pay, never locked out.
  bool planNudge = false;
  int planDaysLeft = 0;

  /// Next debit date, or the trial end date during the trial. ISO text from the server.
  String planRenewsAt = '';
  bool planCancelPending = false;
  String planCheckoutUrl = '';

  /// True while the gateway runs in test mode: screens say so, no real money moves.
  bool planTestMode = false;
  /// A brand-new seller: the subscription has never reached a gateway, so the app holds them on the
  /// AutoPay setup step until the mandate is confirmed. Not dismissible.
  final ValueNotifier<bool> needsSetup = ValueNotifier<bool>(false);
  List<dynamic> planReceipts = const [];

  /// Order opened from the bell: the Orders tab shows it first, highlighted.
  final ValueNotifier<String?> focusOrder = ValueNotifier(null);

  /// Set before openTab(1) to open the Products tab on its stock filter.
  final ValueNotifier<bool> stockFocus = ValueNotifier(false);

  /// Set before openTab(2) to open the Orders tab on this filter group (new, confirmed, ...).
  final ValueNotifier<String?> focusGroup = ValueNotifier(null);
}

/// Loads the shop after sign in, then shows the tabs.
class Gate extends StatefulWidget {
  const Gate(this.api, {super.key, this.deleting});
  final Api api;

  /// A store delete that is still running: the screen shows the no-store state at once.
  final Future<String?>? deleting;
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  Shop? shop;
  String? err;
  bool noShop = false;
  bool _delSeen = false;

  @override
  void initState() {
    super.initState();
    widget.api.reconnected.addListener(_back);
    load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(checkForUpdate(context, widget.api));
    });
  }

  @override
  void dispose() {
    widget.api.reconnected.removeListener(_back);
    super.dispose();
  }

  // A reconnection can arrive many times while one endpoint keeps failing and another keeps
  // answering; without this guard each tick started another load, which called the API again,
  // which reconnected again, and the app span frames forever with nothing on screen changing.
  bool _loading = false;
  void _back() {
    if (_loading) return;
    if (shop == null && !noShop && mounted) load();
  }

  void _open(Map s) {
    final sh = Shop(
      widget.api,
      s['id'] as String,
      s['slug'] as String,
      '${s['name'] ?? ''}',
    );
    setState(() => shop = sh);
    Push.start(sh);
  }

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    try {
      if (widget.deleting != null && !_delSeen) {
        _delSeen = true;
        setState(() => noShop = true);
        unawaited(
          widget.deleting!.then((e) {
            if (e == null || !mounted) return;
            setState(() => noShop = false);
            toast(context, e);
            load();
          }),
        );
        return;
      }
      setState(() => err = null);
      // The last known shop opens the tabs at once; the fresh answer is checked behind it.
      final c = widget.api.peek('/v1/stores');
      if (c is Map &&
          (c['stores'] as List?)?.isNotEmpty == true &&
          shop == null) {
        _open((c['stores'] as List).first as Map);
        unawaited(_check());
        return;
      }
      try {
        final r = await widget.api.call('GET', '/v1/stores') as Map;
        final list = r['stores'] as List;
        if (list.isEmpty) {
          setState(() => noShop = true);
          return;
        }
        _open(list.first as Map);
      } catch (e) {
        if (e is ApiError && e.status == 401 && !widget.api.signedIn) {
          if (mounted)
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => OnboardingScreen(widget.api, startSignin: true),
              ),
            );
          return;
        }
        if (mounted) setState(() => err = errText(e));
      }
    } finally {
      _loading = false;
    }
  }

  Future<void> _check() async {
    try {
      final r = await widget.api.call('GET', '/v1/stores') as Map;
      final list = r['stores'] as List;
      if (!mounted) return;
      if (list.isEmpty) {
        setState(() {
          shop = null;
          noShop = true;
        });
        return;
      }
      final s = list.first as Map;
      if (shop != null &&
          shop!.id == s['id'] &&
          '${s['name'] ?? ''}'.isNotEmpty)
        shop!.name = '${s['name']}';
      if (shop != null &&
          shop!.id == s['id'] &&
          '${s['slug'] ?? ''}'.isNotEmpty)
        shop!.slug = '${s['slug']}';
      if (shop != null && shop!.id != s['id'])
        setState(
          () => shop = null,
        ); // a different shop than the saved one: reopen
      if (shop == null) _open(s);
    } catch (_) {
      /* the saved shop stays on screen */
    }
  }

  @override
  Widget build(BuildContext context) {
    if (noShop) return OnboardingScreen(widget.api, shopOnly: true);
    if (shop != null) return Tabs(shop!);
    final off = widget.api.status.value == 1;
    if (err == null)
      return const Scaffold(body: SafeArea(child: StoreSkeleton()));
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: const BoxDecoration(
                  color: Color(0xFFF1F1F1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  off ? Icons.wifi_off_outlined : Icons.cloud_off_outlined,
                  size: 40,
                  color: brand,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                off ? 'You are offline' : 'Cannot connect',
                style: const TextStyle(
                  fontSize: Tx.h2,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                // One sentence per line, so the last line is never a single orphaned word.
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(
                  err!.contains('. ')
                      ? err!.split('. ').map((x) => x.trim()).join('.\n')
                      : err!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: mut,
                    fontSize: Tx.body,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Big(t('retry'), load),
            ],
          ),
        ),
      ),
    );
  }
}

/// Slim strip shown while the phone is offline or the server is not answering.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner(this.api, {super.key});
  final Api api;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: api.status,
    builder: (_, v, _) => AnimatedSize(
      duration: const Duration(milliseconds: 180),
      child: v == 0
          ? const SizedBox(width: double.infinity)
          : Container(
              width: double.infinity,
              color: const Color(0xFFFFF1D6),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  Icon(
                    v == 1 ? Icons.wifi_off_outlined : Icons.cloud_off_outlined,
                    size: 16,
                    color: const Color(0xFF8A6116),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      v == 1
                          ? 'Offline, showing saved data'
                          : 'Server not answering, showing saved data',
                      style: const TextStyle(
                        fontSize: Tx.cap,
                        color: Color(0xFF8A6116),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
    ),
  );
}

class Tabs extends StatefulWidget {
  const Tabs(this.shop, {super.key});
  final Shop shop;
  @override
  State<Tabs> createState() => _TabsState();
}

class _TabsState extends State<Tabs>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int ix = 0;
  // Tab switch: the incoming page fades up 6 px in 180 ms. Direction follows the tab order, so a
  // move right rises from below and a move left settles from above - the switch reads as movement
  // instead of a flash. The old page leaves at once (IndexedStack); the fade hides the swap.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  int _dir = 1;
  // Reduced motion: the platform flag, not a setting of our own. The page change stays instant in
  // position (no rise) and the crossfade goes very short rather than to zero, because a hard cut
  // on a page change reads as a glitch. ?reduce=1 is a preview-only hook, same as ?err and ?slow.
  bool _reduce = false;
  static bool get _forceReduce => Uri.base.queryParameters['reduce'] == '1';
  Timer? poll;
  void startPoll() {
    poll?.cancel();
    poll = Timer.periodic(
      const Duration(seconds: 30),
      (_) => widget.shop.tick.value++,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      widget.shop.tick.value++;
      startPoll();
    } else {
      poll?.cancel();
      poll = null;
    }
  }

  void jump() {
    final v = widget.shop.tabWanted;
    try {
      if (v < 0 || !mounted) return;
      setState(() {
        _dir = v >= ix ? 1 : -1;
        ix = v;
      });
      _fade.forward(from: 0);
      widget.shop.tab = v;
      widget.shop.tick.value++;
    } finally {
      // Whatever happens above, the request is cleared, so the next tap starts from nothing
      // instead of being swallowed as a repeat.
      widget.shop.tabWanted = -1;
    }
  }

  bool _tickQueued = false;

  /// One reload per burst. The connection signal can land several times in one moment; each of
  /// those used to rebuild every tab, which asked the server again, which signalled again.
  void _back() {
    if (_tickQueued) return;
    _tickQueued = true;
    scheduleMicrotask(() {
      _tickQueued = false;
      if (mounted) widget.shop.tick.value++;
    });
  }

  /// While locked the Store tab is not on screen, so this checks on every tick whether the plan is back (paid, or the switch turned off).
  Future<void> _unlockCheck() async {
    final s = widget.shop;
    if (!s.locked.value) return;
    try {
      final j = await s.api.call('GET', '${s.base}/lite') as Map;
      final pl = j['plan'];
      if (pl is Map && mounted) s.locked.value = pl['locked'] == true;
    } catch (_) {
      /* stays locked until the next try */
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce =
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false) ||
        _forceReduce;
    if (reduce != _reduce) _reduce = reduce;
    final want = reduce
        ? const Duration(milliseconds: 80)
        : const Duration(milliseconds: 200);
    if (_fade.duration != want) _fade.duration = want;
  }

  @override
  void initState() {
    super.initState();
    widget.shop.api.reconnected.addListener(_back);
    widget.shop.tabRequest.addListener(jump);
    widget.shop.tick.addListener(_unlockCheck);
    WidgetsBinding.instance.addObserver(this);
    startPoll();
  }

  @override
  void dispose() {
    widget.shop.api.reconnected.removeListener(_back);
    poll?.cancel();
    _fade.dispose();
    WidgetsBinding.instance.removeObserver(this);
    widget.shop.tabRequest.removeListener(jump);
    widget.shop.tick.removeListener(_unlockCheck);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.shop;
    if (deskLayout(context)) return Desk(s);
    Widget gated(Widget page) => ValueListenableBuilder<bool>(
      valueListenable: s.locked,
      builder: (_, l, _) => ValueListenableBuilder<bool>(
        valueListenable: s.needsSetup,
        builder: (_, ns, _) => ns ? PlanSetup(s) : (l ? PlanLock(s) : page),
      ),
    );
    final pages = [
      gated(StoreTab(s)),
      gated(ProductsTab(s)),
      gated(OrdersTab(s)),
      SettingsTab(s),
    ];
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      // Android back steps one level at a time: dialogs and pushed pages pop above this, any other tab
      // steps back to My Store first, and only My Store lets the app leave. Never a full exit from the middle.
      builder: (_, _, _) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) {
            return;
          }
          if (ix != 0) {
            setState(() {
              _dir = -1;
              ix = 0;
            });
            _fade.forward(from: 0);
            s.tab = 0;
            s.tick.value++;
          } else {
            SystemNavigator.pop();
          }
        },
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: AnimatedBuilder(
                    animation: _fade,
                    builder: (_, child) {
                      // easeInOut, not kEaseOut: kEaseOut finishes most of the travel in the first 50 ms of a
                      // 200 ms run, which reads as a pop. This spends the travel across the whole duration.
                      final v = Curves.easeInOut.transform(_fade.value);
                      final rise = _reduce ? 0.0 : (1 - v) * 6 * _dir;
                      return Opacity(
                        opacity: v,
                        child: Transform.translate(
                          offset: Offset(0, rise),
                          child: child,
                        ),
                      );
                    },
                    child: IndexedStack(index: ix, children: pages),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: FloatNav(
            index: ix,
            onTap: (i) {
              if (i != ix) {
                HapticFeedback.mediumImpact();
                _fade.forward(from: 0);
              }
              setState(() {
                _dir = i >= ix ? 1 : -1;
                ix = i;
              });
              s.tab = i;
              s.tick.value++;
            },
            items: [
              // The site's own four icons (store, box, shopping bag for Orders, gear), line when idle and filled when
              // chosen. No shape sits behind the chosen tab: the glyph itself carries the state.
              FloatNavItem('store', t('mystore')),
              FloatNavItem('package', t('products')),
              FloatNavItem('bag', t('orders'), badge: s.orderBadge),
              FloatNavItem('settings', t('settings')),
            ],
          ),
        ),
      ),
    );
  }
}

class FloatNavItem {
  const FloatNavItem(this.icon, this.label, {this.badge});
  final String icon;
  final String label;
  final ValueListenable<int>? badge;
}

/// Floating pill navigation: detached from the screen edges, soft shadow, the chosen tab sits in a dark circle.
class FloatNav extends StatelessWidget {
  const FloatNav({
    super.key,
    required this.index,
    required this.onTap,
    required this.items,
  });
  final int index;
  final ValueChanged<int> onTap;
  final List<FloatNavItem> items;
  @override
  Widget build(BuildContext context) {
    // The bar keeps a fixed size: large system text must not push it around.
    final ts = MediaQuery.textScalerOf(context);
    return ColoredBox(
      color: bg,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: ts.clamp(minScaleFactor: 1, maxScaleFactor: 1.15),
            ),
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(34),
                border: Border.all(color: const Color(0x0F0D0D0D)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0F0D0D0D),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                  BoxShadow(
                    color: Color(0x260D0D0D),
                    blurRadius: 32,
                    offset: Offset(0, 14),
                    spreadRadius: -10,
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _FloatNavTab(
                        item: items[i],
                        on: i == index,
                        onTap: () => onTap(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatNavTab extends StatelessWidget {
  const _FloatNavTab({
    required this.item,
    required this.on,
    required this.onTap,
  });
  final FloatNavItem item;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final reduce =
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false) ||
        Uri.base.queryParameters['reduce'] == '1';
    final Widget base = NavIcon(
      name: item.icon,
      active: on,
      color: on ? ink : mut,
      cut: Colors.white,
      size: 22,
    );
    // The chosen glyph settles in: a 160 ms 6% scale with the fade, so the selection lands on the
    // icon instead of the icon changing between frames.
    Widget icon = TweenAnimationBuilder<double>(
      key: ValueKey<bool>(on),
      tween: Tween(begin: (on && !reduce) ? 0.94 : 1, end: 1),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 160),
      curve: Curves.easeInOut,
      builder: (_, t, child) => Opacity(
        opacity: on ? 0.55 + 0.45 * t : 1,
        child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
      ),
      child: base,
    );
    if (item.badge != null) {
      icon = ValueListenableBuilder<int>(
        valueListenable: item.badge!,
        builder: (_, n, _) =>
            Badge(isLabelVisible: n > 0, label: Text('$n'), child: base),
      );
    }
    return Semantics(
      button: true,
      selected: on,
      label: item.label,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        highlightShape: BoxShape.circle,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(width: 40, height: 40, child: Center(child: icon)),
            const SizedBox(height: 1),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: Tx.micro,
                height: 1.1,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                color: on ? ink : mut,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

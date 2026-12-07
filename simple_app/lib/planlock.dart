import 'package:material_ui/material_ui.dart';
import 'home.dart';
import 'theme.dart';

/// Starts the online subscription: the worker creates the gateway subscription and returns its checkout page, which opens in the browser.
Future<void> subscribeOnline(BuildContext context, Shop shop) async {
  try {
    final r = await shop.api.call('POST', '${shop.base}/billing/subscribe', <String, dynamic>{}) as Map;
    final u = Uri.tryParse('${r['checkout_url'] ?? ''}');
    if (u != null && u.scheme == 'https' && await openPage(u) && context.mounted) {
      toast(context, r['mode'] == 'test' ? 'Test mode: no real money moves.' : 'Finish the payment in your UPI app.');
      return;
    }
  } catch (_) {/* fall through to the message below */}
  if (context.mounted) toast(context, 'Online payment is not available right now.');
}

/// Shown instead of Store, Products and Orders when plans are switched on and this shop has no plan left.
/// Settings stays open: that is where the seller pays, signs out or deletes the shop.
class PlanLock extends StatelessWidget {
  const PlanLock(this.shop, {super.key});
  final Shop shop;

  @override
  Widget build(BuildContext context) {
    final price = shop.priceRupees;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 84, height: 84,
                decoration: const BoxDecoration(color: Color(0xFFF6D8E3), shape: BoxShape.circle),
                child: const Icon(Icons.lock_outline_rounded, size: 40, color: acc),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Choose a plan', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ink)),
            const SizedBox(height: 8),
            const Text('Your free period has ended. Pick a plan to open your shop again. Your products and orders are safe.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: mut)),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: line)),
              child: Row(children: [
                Container(width: 40, height: 40, decoration: const BoxDecoration(color: Color(0xFFF6D8E3), shape: BoxShape.circle), child: const Icon(Icons.storefront_rounded, size: 21, color: acc)),
                const SizedBox(width: 12),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Shopmate', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink)),
                  Text('Your online shop', style: TextStyle(fontSize: 13, color: mut)),
                ])),
                if (price != null) Text('\u20B9$price/mo', key: const Key('plan_price'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink)),
              ]),
            ),
            const SizedBox(height: 16),
            if (shop.subscribeAvailable) ...[
              SizedBox(
                height: 52,
                child: FilledButton(
                  key: const Key('plan_subscribe'),
                  style: FilledButton.styleFrom(backgroundColor: ink, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: () => subscribeOnline(context, shop),
                  child: const Text('Subscribe online', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('plan_pay'),
                style: FilledButton.styleFrom(backgroundColor: acc, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                onPressed: () => shop.goTab.value = 3,
                child: const Text('Continue to payment', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

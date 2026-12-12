import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'home.dart';
import 'theme.dart';

/// Plan billing entry points. The trial-start screen is one premium hero: a bold pink gradient
/// with floating fashion art (hanger, bag, tag, sparkles - all vector, no assets), big type,
/// the price in the subline only, and one rounded button. Nothing here charges money by itself;
/// the worker talks to the gateway, and until the owner adds gateway keys every subscribe call stays off.

/// Starts the plan payment. The worker asks Cashfree for a mandate authorisation and hands back one
/// deep link per UPI app; opening that link puts the seller straight into their UPI app with the
/// amount already filled, which is the flow he asked for. Only when no app answers does it fall back
/// to Cashfree's hosted page. Our own UI never shows a code to scan.
Future<void> subscribeOnline(BuildContext context, Shop shop) async {
  try {
    final r = await shop.api.call('POST', '${shop.base}/billing/subscribe', <String, dynamic>{}) as Map;
    final intents = (r['upi_intent'] as Map?) ?? const {};
    for (final v in intents.values) {
      final u = Uri.tryParse('$v');
      if (u == null || '$v'.trim().isEmpty) continue;
      // One attempt is enough: if the phone has no UPI app, every link fails the same way.
      if (await openPage(u) && context.mounted) {
        toast(context, r['mode'] == 'test' ? 'Test mode: no real money moves.' : 'Approve the mandate in your UPI app, then come back.');
        return;
      }
      break;
    }
    final u = Uri.tryParse('${r['checkout_url'] ?? ''}');
    if (u != null && u.scheme == 'https' && await openPage(u) && context.mounted) {
      toast(context, r['mode'] == 'test' ? 'Test mode: no real money moves.' : 'Finish the payment on the page, then come back.');
      return;
    }
  } catch (_) {/* fall through to the message below */}
  if (context.mounted) toast(context, 'No UPI app answered and the payment page did not open. Try again.');
}

/// The setup gate a brand-new seller lands on after onboarding: the ₹2 AutoPay authorisation, which is
/// refunded once the mandate is set up, then 7 days free. It is not dismissible - the app opens only
/// after the webhook confirms the mandate - and it shows no code to scan.
class PlanSetup extends StatelessWidget {
  const PlanSetup(this.shop, {super.key});
  final Shop shop;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 84, height: 84,
                decoration: const BoxDecoration(color: Color(0xFFF1F1F1), shape: BoxShape.circle),
                child: const Icon(Icons.autorenew_rounded, size: 40, color: brand),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Set up your plan', key: Key('plan_setup_title'), textAlign: TextAlign.center, style: TextStyle(fontSize: Tx.h1, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 8),
            const Text('One last step. Set up the AutoPay with Rs 2 now - it comes back to you as soon as the AutoPay is set up - and your shop opens for 7 days free. After that it is Rs 69 a month.', textAlign: TextAlign.center, style: TextStyle(fontSize: Tx.body, height: 1.45, color: mut)),
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('plan_setup_pay'),
                style: FilledButton.styleFrom(backgroundColor: ink, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () => subscribeOnline(context, shop),
                child: const Text('Set up AutoPay', style: TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Your shop opens by itself the moment the AutoPay is confirmed. Keep this screen open or come back to it.', textAlign: TextAlign.center, style: TextStyle(fontSize: Tx.sm, color: mut, height: 1.4)),
          ]),
        ),
      ),
    );
  }
}

/// Shown instead of Store, Products and Orders when plans are switched on and this shop has no plan left.
/// Settings stays open: that is where the seller pays, signs out or deletes the shop.
class PlanLock extends StatelessWidget {
  const PlanLock(this.shop, {super.key});
  final Shop shop;

  @override
  Widget build(BuildContext context) {
    // No plan yet and online subscribe exists: the trial prompt.
    if (shop.planState == 'pending' && shop.subscribeAvailable) return TrialStartScreen(shop, key: const Key('trial_start'));
    // The plan price the server sends, with a built-in fallback so the screen never shows a blank amount.
    final price = shop.priceRupees ?? 69;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 84, height: 84,
                decoration: const BoxDecoration(color: Color(0xFFF1F1F1), shape: BoxShape.circle),
                child: const Icon(Icons.lock_outline, size: 40, color: brand),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Choose a plan', textAlign: TextAlign.center, style: TextStyle(fontSize: Tx.h1, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 8),
            const Text('Your free period has ended. Pick a plan to open your shop again. Your products and orders are safe.', textAlign: TextAlign.center, style: TextStyle(fontSize: Tx.body, height: 1.4, color: mut)),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
              child: Row(children: [
                Container(width: 40, height: 40, decoration: const BoxDecoration(color: Color(0xFFF1F1F1), shape: BoxShape.circle), child: const Icon(Icons.storefront_outlined, size: 21, color: brand)),
                const SizedBox(width: 12),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Shopmate', style: TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w700, color: ink)),
                  Text('Your online shop', style: TextStyle(fontSize: Tx.sm, color: mut)),
                ])),
                Text('\u20B9$price/mo', key: const Key('plan_price'), style: const TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w700, color: ink)),
              ]),
            ),
            const SizedBox(height: 16),
            if (shop.subscribeAvailable) ...[
              SizedBox(
                height: 52,
                child: FilledButton(
                  key: const Key('plan_subscribe'),
                  style: FilledButton.styleFrom(backgroundColor: ink, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: () => subscribeOnline(context, shop),
                  child: const Text('Subscribe online', style: TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('plan_pay'),
                style: FilledButton.styleFrom(backgroundColor: acc, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () => shop.openTab(3),
                child: const Text('Continue to payment', style: TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One floating fashion chip: a soft white disc with a pink line icon, drifting slowly up and down.
class _FloatChip extends StatelessWidget {
  const _FloatChip({required this.icon, required this.size, required this.phase, required this.t, this.angle = 0, this.faded = false});
  final IconData icon;
  final double size;
  final double phase; // 0..1, offsets the drift so the chips don't move in lockstep
  final double t; // 0..1 animation value
  final double angle;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final dy = math.sin((t + phase) * 2 * math.pi) * 7;
    return Transform.translate(
      offset: Offset(0, dy),
      child: Transform.rotate(
        angle: angle,
        child: Container(
          width: size, height: size,
          decoration: BoxDecoration(color: faded ? const Color(0xFFE3E3E3) : Colors.white, shape: BoxShape.circle, border: faded ? null : Border.all(color: line), boxShadow: faded ? null : const [BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1))]),
          child: Icon(icon, size: size * 0.56, color: faded ? mut : const Color(0xFF303030)),
        ),
      ),
    );
  }
}

/// The trial prompt: hero art, then a white sheet with rounded top corners overlapping it.
class TrialStartScreen extends StatefulWidget {
  const TrialStartScreen(this.shop, {super.key});
  final Shop shop;
  @override
  State<TrialStartScreen> createState() => _TrialStartState();
}

class _TrialStartState extends State<TrialStartScreen> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  @override
  void dispose() { c.dispose(); super.dispose(); }

  Widget art(double t, {double scale = 1}) => LayoutBuilder(builder: (_, bc) {
        final w = bc.maxWidth;
        return Stack(children: [
          // soft glow discs behind the chips
          Positioned(left: w * 0.08, top: 40, child: Container(width: 190 * scale, height: 190 * scale, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x0F1A1A1A)))),
          Positioned(right: w * 0.02, top: 120 * scale, child: Container(width: 130 * scale, height: 130 * scale, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x0A1A1A1A)))),
          Positioned(left: w * 0.16, top: 70 * scale, child: _FloatChip(icon: Icons.checkroom_outlined, size: 92 * scale, phase: 0, t: t, angle: -0.12)),
          Positioned(right: w * 0.14, top: 44 * scale, child: _FloatChip(icon: Icons.shopping_bag_outlined, size: 66 * scale, phase: 0.35, t: t, angle: 0.1)),
          Positioned(left: w * 0.52, top: 150 * scale, child: _FloatChip(icon: Icons.local_offer_outlined, size: 54 * scale, phase: 0.6, t: t, angle: 0.35)),
          Positioned(left: w * 0.08, top: 190 * scale, child: _FloatChip(icon: Icons.auto_awesome, size: 44 * scale, phase: 0.8, t: t, faded: true)),
          Positioned(right: w * 0.06, top: 200 * scale, child: _FloatChip(icon: Icons.auto_awesome, size: 34 * scale, phase: 0.2, t: t, faded: true)),
        ]);
      });

  static const heroBg = Color(0xFFF1F1F1);

  Widget cta(BuildContext context, {bool dark = true}) => SizedBox(
        height: 52,
        child: FilledButton(
          key: const Key('plan_subscribe'),
          style: FilledButton.styleFrom(backgroundColor: dark ? ink : Colors.white, foregroundColor: dark ? Colors.white : brand, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: () => subscribeOnline(context, widget.shop),
          child: const Text('Start with ₹2', style: TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w700)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (_, _) {
        final t = c.value;
        // variant 3: hero art, white sheet overlapping with rounded top corners
        return Container(
          color: heroBg,
          child: Column(children: [
            Expanded(flex: 10, child: art(t, scale: 1.05)),
            Expanded(
              flex: 9,
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(16)), border: Border(top: BorderSide(color: line), left: BorderSide(color: line), right: BorderSide(color: line))),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Spacer(flex: 2),
                    RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(style: DefaultTextStyle.of(context).style.copyWith(fontSize: Tx.display, fontWeight: FontWeight.w700, letterSpacing: 0, height: 1.1), children: const [
                        TextSpan(text: 'Try Shopmate ', style: TextStyle(color: ink)),
                        TextSpan(text: 'free', style: TextStyle(color: brand)),
                      ]),
                    ),
                    const Spacer(flex: 3),
                    cta(context),
                    const SizedBox(height: 32),
                  ]),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'home.dart';
import 'i18n.dart';
import 'theme.dart';
import 'upi.dart';

/// Paying for the plan, in the shape the seller already knows from the order payment step: the
/// amount, a code to scan, the UPI ID under it, one button that opens a UPI app, and where to send
/// the reference afterwards.
///
/// Reachable from Settings for every shop at any time, whatever its plan state says. Nothing here
/// depends on a server setting: the amount comes from the plan price the server sends, the UPI ID
/// from the server when it has one and from the built-in value when it does not.
class PlanPayScreen extends StatefulWidget {
  const PlanPayScreen(this.shop, {super.key, this.serverVpa = ''});
  final Shop shop;
  final String serverVpa;

  @override
  State<PlanPayScreen> createState() => _PlanPayScreenState();
}

class _PlanPayScreenState extends State<PlanPayScreen> {
  final ref = TextEditingController();
  bool busy = false;
  bool bad = false;

  @override
  void dispose() {
    ref.dispose();
    super.dispose();
  }

  String get vpa => widget.serverVpa.trim().isEmpty ? upiVpa : widget.serverVpa.trim();

  int get amountPaise => (widget.shop.priceRupees ?? planPriceFallbackRupees) * 100;

  Future<void> sendRef() async {
    final t = ref.text.trim();
    if (t.isEmpty) {
      setState(() => bad = true);
      return;
    }
    setState(() {
      busy = true;
      bad = false;
    });
    try {
      await widget.shop.api.call('POST', '${widget.shop.base}/billing/lite-payments', {'upi_ref': t});
      if (!mounted) return;
      ref.clear();
      toast(context, 'Sent. Your plan opens as soon as Shopmate confirms the payment.');
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      if (e is ApiError && e.code == 'invalid') {
        setState(() => bad = true);
      } else {
        toast(context, errText(e));
      }
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: ink), onPressed: () => Navigator.of(context).maybePop()),
        title: const Text('Pay for your plan', style: TextStyle(fontSize: Tx.h2, fontWeight: FontWeight.w500, color: ink)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
                  child: PayByUpi(
                    key: const Key('plan_pay_upi'),
                    amountPaise: amountPaise,
                    note: 'Shopmate plan',
                    vpa: vpa,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Send the reference', style: TextStyle(fontSize: Tx.h3, fontWeight: FontWeight.w500, color: ink)),
                      const SizedBox(height: 6),
                      const Text('After you pay, type the UPI reference number here so Shopmate can confirm it.', style: TextStyle(fontSize: Tx.body, height: 1.4, color: mut)),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('plan_pay_ref'),
                        controller: ref,
                        style: TxStyles.h3,
                        onChanged: (_) {
                          if (bad) setState(() => bad = false);
                        },
                        decoration: badFieldDec(bad, hintText: 'UPI reference number'),
                      ),
                      const SizedBox(height: 12),
                      Big('I have paid', sendRef, busy: busy, key: const Key('plan_pay_send')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

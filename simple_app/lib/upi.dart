import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'api.dart';
import 'theme.dart';

/// The built-in UPI details. The seller sets these once and every payment step uses them, so the
/// payment screen works on a server that has no UPI settings of its own: the built-in value is the
/// fallback, never a reason to hide the screen. Empty means payments are not set up, and the payment
/// step then says so instead of showing a code that would send money nowhere.
String upiVpa = 'sabeelckd4@okicici';
String upiPayee = 'Shopmate';

/// The plan price in rupees when the server has not sent one. Mirrors the worker's LITE_PRICE_PAISE,
/// so the payment screen shows an amount even on a response that is missing the plan block.
const int planPriceFallbackRupees = 69;

/// The UPI intent the QR encodes and the button opens. Both carry the same string, so a buyer who
/// scans and a buyer who taps pay exactly the same thing.
///
/// No network call: the code is drawn from this string inside the app.
String upiIntent({required int amountPaise, String note = '', String? vpa}) {
  final rupees = (amountPaise / 100).toStringAsFixed(2);
  final id = (vpa ?? upiVpa).trim();
  final q = <String, String>{
    'pa': id,
    'pn': upiPayee.isEmpty ? id : upiPayee,
    'am': rupees,
    'cu': 'INR',
    if (note.isNotEmpty) 'tn': note,
  };
  // Uri encodes the values; UPI apps expect percent-encoded query values, not spaces and @ raw.
  return Uri(scheme: 'upi', host: 'pay', queryParameters: q).toString();
}

/// True when the shop can take a UPI payment at all. A VPA that is not the right shape is treated the
/// same as no VPA: a code that cannot be paid is worse than a plain sentence saying so.
bool get upiReady => upiReadyFor(upiVpa);

/// The same shape check for any UPI ID, so a server-supplied one is validated the same way.
bool upiReadyFor(String vpa) => RegExp(r'^[a-zA-Z0-9.\-_]{2,256}@[a-zA-Z]{2,64}$').hasMatch(vpa.trim());

/// The plan payment step: a code to scan, a button that opens the seller's UPI app, and the plain
/// truth that a UPI code gives no callback, so Shopmate confirms the payment themselves.
class PayByUpi extends StatelessWidget {
  const PayByUpi({super.key, required this.amountPaise, this.note = '', this.caption, this.vpa});
  final int amountPaise;
  final String note;
  /// Overrides the closing sentence, which is written for a buyer paying a seller.
  final String? caption;
  /// The UPI ID to pay. The built-in one is used when this is null or empty.
  final String? vpa;

  @override
  Widget build(BuildContext context) {
    final id = (vpa == null || vpa!.trim().isEmpty) ? upiVpa : vpa!.trim();
    if (!upiReadyFor(id)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 8),
          Text('Payments are not set up yet', style: TxStyles.h2),
          const SizedBox(height: 8),
          const Text(
            "This screen shows a UPI ID to pay. Nothing is charged until one is set.",
            style: TextStyle(color: mut, fontSize: Tx.body, height: 1.45),
          ),
        ]),
      );
    }
    final intent = upiIntent(amountPaise: amountPaise, note: note, vpa: id);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
        const SizedBox(height: 4),
        Text(rupees(amountPaise), style: TxStyles.display),
        const SizedBox(height: 4),
        const Text('Scan with any UPI app', style: TextStyle(color: mut, fontSize: Tx.body)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
          child: QrImageView(
            key: ValueKey(intent),
            data: intent,
            size: 208,
            padding: EdgeInsets.zero,
            backgroundColor: Colors.white,
            eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: ink),
            dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: ink),
          ),
        ),
        const SizedBox(height: 12),
        Text(id, style: const TextStyle(color: mut, fontSize: Tx.body, letterSpacing: 0)),
        const SizedBox(height: 16),
        Big('Open UPI app', () async {
          final ok = await openPage(Uri.parse(intent));
          if (!ok && context.mounted) {
            toast(context, 'No UPI app answered on this phone. Scan the code with any UPI app instead.');
          }
        }, icon: Icons.open_in_new_rounded, height: 46, oneLine: true),
        const SizedBox(height: 10),
        Text(
          caption ?? 'A UPI code does not tell the app when money arrives. After you pay, send the reference number and the plan opens once Shopmate confirms it.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: mut, fontSize: Tx.cap, height: 1.4),
        ),
      ]),
    );
  }
}


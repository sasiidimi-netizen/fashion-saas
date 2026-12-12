import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'api.dart';
import 'theme.dart';

/// The shop's own UPI details. One place to change: the seller sets these once and every payment step
/// uses them. Empty means payments are not set up, and the payment step says so instead of showing a
/// code that would send money nowhere.
String upiVpa = 'sabeelckd4@okicici';
String upiPayee = 'Shopmate';

/// The UPI intent the QR encodes and the button opens. Both carry the same string, so a buyer who
/// scans and a buyer who taps pay exactly the same thing.
///
/// No network call: the code is drawn from this string inside the app.
String upiIntent({required int amountPaise, String note = ''}) {
  final rupees = (amountPaise / 100).toStringAsFixed(2);
  final q = <String, String>{
    'pa': upiVpa,
    'pn': upiPayee.isEmpty ? upiVpa : upiPayee,
    'am': rupees,
    'cu': 'INR',
    if (note.isNotEmpty) 'tn': note,
  };
  // Uri encodes the values; UPI apps expect percent-encoded query values, not spaces and @ raw.
  return Uri(scheme: 'upi', host: 'pay', queryParameters: q).toString();
}

/// True when the shop can take a UPI payment at all. A VPA that is not the right shape is treated the
/// same as no VPA: a code that cannot be paid is worse than a plain sentence saying so.
bool get upiReady => RegExp(r'^[a-zA-Z0-9.\-_]{2,256}@[a-zA-Z]{2,64}$').hasMatch(upiVpa.trim());

/// The payment step: a code to scan, a button that opens the buyer's UPI app, and the plain truth
/// that a UPI code gives no callback, so the seller confirms the payment themselves.
class PayByUpi extends StatelessWidget {
  const PayByUpi({super.key, required this.amountPaise, this.note = '', this.orderNumber, this.caption});
  final int amountPaise;
  final String note;
  final Object? orderNumber;
  /// Overrides the closing sentence, which is written for a buyer paying a seller.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    if (!upiReady) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 8),
          Text('Payments are not set up yet', style: TxStyles.h2),
          const SizedBox(height: 8),
          const Text(
            "Add your shop's UPI ID and a buyer can pay by scanning a code here. Nothing is charged until you do.",
            style: TextStyle(color: mut, fontSize: Tx.body, height: 1.45),
          ),
        ]),
      );
    }
    final intent = upiIntent(amountPaise: amountPaise, note: note.isEmpty ? 'Order ${orderNumber ?? ''}'.trim() : note);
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
        Text(upiVpa, style: const TextStyle(color: mut, fontSize: Tx.body, letterSpacing: 0)),
        const SizedBox(height: 16),
        Big('Open UPI app', () async {
          final ok = await openPage(Uri.parse(intent));
          if (!ok && context.mounted) {
            toast(context, 'No UPI app answered on this phone. Scan the code with any UPI app instead.');
          }
        }, icon: Icons.open_in_new_rounded, height: 46, oneLine: true),
        const SizedBox(height: 10),
        Text(
          caption ?? 'A UPI code does not tell the app when money arrives. Once the buyer pays, check your UPI app and mark the order yourself.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: mut, fontSize: Tx.cap, height: 1.4),
        ),
      ]),
    );
  }
}

/// Opens the payment step for one order, in the same sheet shape the rest of the app uses.
Future<void> openPayByUpi(BuildContext context, Map order) async {
  final amount = (order['total_paise'] as num?)?.toInt() ?? 0;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 10),
          PayByUpi(amountPaise: amount, orderNumber: order['number']),
        ]),
      ),
    ),
  );
}

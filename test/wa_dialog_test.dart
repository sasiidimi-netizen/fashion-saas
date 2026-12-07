import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_link/phone_field.dart';
import 'package:shop_link/countries.dart';
import 'package:shop_link/theme.dart';

void main() {
  for (final f in [1.0, 1.5]) {
    testWidgets('WhatsApp dialog shows the whole number at font $f', (tester) async {
      tester.view.physicalSize = const Size(720, 1500);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      final c = TextEditingController(text: '9961131973');
      final cc = ValueNotifier(splitStored('+919961131973').$1);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        builder: (ctx, w) => MediaQuery(data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(f)), child: w!),
        home: Scaffold(body: Builder(builder: (ctx) => TextButton(onPressed: () => showDialog(context: ctx, builder: (_) => AlertDialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
          titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 6),
          contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          title: const Text('WhatsApp'),
          content: PhoneField(controller: c, country: cc, label: ''),
          actions: [TextButton(onPressed: () {}, child: const Text('Cancel')), FilledButton(onPressed: () {}, child: const Text('Save'))],
        )), child: const Text('open')))),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(find.byType(AlertDialog), matchesGoldenFile('goldens/wa_dialog_$f.png'));
    });
  }
}

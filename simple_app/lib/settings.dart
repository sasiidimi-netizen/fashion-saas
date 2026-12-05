import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'auth.dart';
import 'home.dart';
import 'push.dart';
import 'i18n.dart';
import 'theme.dart';

/// Tab 4: shop details, delivery, plan and language.
class SettingsTab extends StatefulWidget {
  const SettingsTab(this.shop, {super.key});
  final Shop shop;
  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final name = TextEditingController(), wa = TextEditingController(), fee = TextEditingController(), ref = TextEditingController();
  Map? set, ov;
  bool delivery = true, pickup = true, busy = false, loaded = false;
  String? err, payErr;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final a = await widget.shop.api.call('GET', '${widget.shop.base}/lite/settings') as Map;
      final b = await widget.shop.api.call('GET', '${widget.shop.base}/lite') as Map;
      if (!mounted) return;
      setState(() {
        set = a; ov = b; loaded = true; err = null;
        name.text = '${a['name']}';
        wa.text = '${a['whatsapp'] ?? ''}';
        delivery = a['delivery'] == true;
        pickup = a['pickup'] == true;
        final z = (a['zones'] as List?) ?? [];
        fee.text = z.isEmpty ? '0' : '${((z.first as Map)['fee_paise'] as num) ~/ 100}';
      });
    } catch (e) {
      if (mounted) setState(() => err = errText(e));
    }
  }

  Future<void> save() async {
    final w = wa.text.replaceAll(RegExp(r'\D'), '');
    final w10 = w.length > 10 ? w.substring(w.length - 10) : w;
    final f = int.tryParse(fee.text.trim().isEmpty ? '0' : fee.text.trim());
    if (name.text.trim().length < 2 || !RegExp(r'^[6-9]\d{9}$').hasMatch(w10) || f == null || f < 0) { toast(context, errText(Exception('x'), 'invalid')); return; }
    if (!delivery && !pickup) pickup = true;
    setState(() => busy = true);
    try {
      await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/settings', {'name': name.text.trim(), 'whatsapp': w10, 'delivery': delivery, 'pickup': pickup});
      final z = (set?['zones'] as List?) ?? [];
      if (delivery) {
        if (z.isEmpty) {
          await widget.shop.api.call('POST', '${widget.shop.base}/lite/zones', {'name': 'Delivery', 'fee_paise': f * 100});
        } else if ((z.first as Map)['fee_paise'] != f * 100) {
          await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/zones/${(z.first as Map)['id']}', {'fee_paise': f * 100});
        }
      }
      await load();
      if (mounted) toast(context, t('saved'));
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> sendRef() async {
    setState(() { busy = true; payErr = null; });
    try {
      await widget.shop.api.call('POST', '${widget.shop.base}/billing/lite-payments', {'upi_ref': ref.text.trim()});
      ref.clear();
      await load();
    } catch (e) {
      if (mounted) setState(() => payErr = e is ApiError && e.code == 'invalid' ? t('upiref') : errText(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Widget label(String x) => Padding(padding: const EdgeInsets.only(left: 4, bottom: 8, top: 16), child: Text(x, style: const TextStyle(color: mut, fontSize: 14)));

  bool showPlan = false;

  Widget toggle(String text, bool v, ValueChanged<bool> on) => Card1(pad: 4, child: SwitchListTile(value: v, onChanged: on, title: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)), activeThumbColor: ink, activeTrackColor: lime));

  @override
  Widget build(BuildContext context) {
    final plan = ov?['plan'] as Map?, pay = ov?['pay'] as Map?;
    final pending = ((ov?['payments'] as List?) ?? []).any((p) => (p as Map)['status'] == 'pending');
    return ListView(padding: const EdgeInsets.only(bottom: 30), children: [
      ValueListenableBuilder<String>(valueListenable: lang, builder: (_, v, _) => TabHead(t('settings'), lang: v, onLang: (c) => setLang(widget.shop.api, c))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: !loaded
            ? Padding(padding: const EdgeInsets.only(top: 60), child: Center(child: err == null ? const CircularProgressIndicator(color: ink) : Column(children: [Text(err!), const SizedBox(height: 12), Big(t('retry'), load)])))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                label(t('shopname')),
                TextField(controller: name, style: const TextStyle(fontSize: 17)),
                label(t('wanumber')),
                TextField(controller: wa, keyboardType: TextInputType.phone, style: const TextStyle(fontSize: 17)),
                const SizedBox(height: 14),
                Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(tilePadding: EdgeInsets.zero, title: Text(t('more'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)), children: [
                toggle(t('delivery_on'), delivery, (v) => setState(() { delivery = v; if (!v && !pickup) pickup = true; })),
                if (delivery) ...[label(t('fee')), TextField(controller: fee, keyboardType: TextInputType.number, style: const TextStyle(fontSize: 17)), const SizedBox(height: 12)],
                toggle(t('pickup_on'), pickup, (v) => setState(() { pickup = v; if (!v && !delivery) delivery = true; })),
                ])),
                const SizedBox(height: 4),
                Big(t('save'), save, busy: busy),
                if (plan != null) ...[
                  label(t('plan')),
                  Card1(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [Expanded(child: Text(plan['state'] == 'active' ? '${plan['days_left']} ${t('daysleft')}' : plan['state'] == 'expired' ? t('expired') : t('freeacct'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                        if (plan['state'] == 'trial') TextButton(onPressed: () => setState(() => showPlan = !showPlan), child: Text(t('upgrade'), style: const TextStyle(color: mut))),
                      ]),
                      if (plan['state'] == 'expired' || showPlan) ...[
                        const SizedBox(height: 12),
                        if (pay != null && '${pay['upi_id']}'.isNotEmpty) ...[
                          Text(t('payupi'), style: const TextStyle(color: mut, fontSize: 15)),
                          const SizedBox(height: 8),
                          Row(children: [
                            Expanded(child: SelectableText('${pay['upi_id']}${'${pay['payee']}'.isEmpty ? '' : '  (${pay['payee']})'}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                            IconButton(onPressed: () async { await Clipboard.setData(ClipboardData(text: '${pay['upi_id']}')); if (context.mounted) toast(context, t('copied')); }, icon: const Icon(Icons.copy_outlined)),
                          ]),
                          const SizedBox(height: 8),
                          if (pending) Text(t('pending'), style: const TextStyle(color: mut, fontSize: 15)) else ...[
                            TextField(controller: ref, style: const TextStyle(fontSize: 17), decoration: InputDecoration(hintText: t('upiref'))),
                            if (payErr != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(payErr!, style: const TextStyle(color: Color(0xFFB3261E)))),
                            const SizedBox(height: 10),
                            Big(t('sendref'), sendRef, busy: busy),
                          ],
                        ],
                      ],
                    ]),
                  ),
                ],
                const SizedBox(height: 10),
                Big(t('logout'), () async { await Push.stop(widget.shop); await widget.shop.api.logout(); if (context.mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => AuthScreen(widget.shop.api)), (_) => false); }, color: Colors.white, border: true),
              ]),
      ),
    ]);
  }
}

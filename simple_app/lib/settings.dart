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
  final name = TextEditingController(), wa = TextEditingController(), fee = TextEditingController(), ref = TextEditingController(), ret = TextEditingController();
  Map? set, ov;
  bool delivery = true, pickup = true, busy = false, loaded = false, paused = false, notify = true;
  String? err, payErr;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final both = await Future.wait([widget.shop.api.call('GET', '${widget.shop.base}/lite/settings'), widget.shop.api.call('GET', '${widget.shop.base}/lite')]);
      final a = both[0] as Map, b = both[1] as Map;
      if (!mounted) return;
      setState(() {
        set = a; ov = b; loaded = true; err = null;
        name.text = '${a['name']}';
        wa.text = '${a['whatsapp'] ?? ''}';
        delivery = a['delivery'] == true;
        pickup = a['pickup'] == true;
        ret.text = RegExp(r'\d+').firstMatch('${a['returns'] ?? ''}')?.group(0) ?? '';
        paused = a['paused'] == true;
        notify = a['notify'] != false;
        final z = (a['zones'] as List?) ?? [];
        fee.text = z.isEmpty ? '0' : '${((z.first as Map)['fee_paise'] as num) ~/ 100}';
      });
    } catch (e) {
      if (mounted) setState(() => err = errText(e));
    }
  }

  Future<void> patch(Map<String, dynamic> body) async {
    try {
      await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/settings', body);
      await load();
      if (mounted) toast(context, t('saved'));
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> saveFee(int f) async {
    try {
      final z = (set?['zones'] as List?) ?? [];
      if (z.isEmpty) {
        await widget.shop.api.call('POST', '${widget.shop.base}/lite/zones', {'name': 'Delivery', 'fee_paise': f * 100});
      } else {
        await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/zones/${(z.first as Map)['id']}', {'fee_paise': f * 100});
      }
      await load();
      if (mounted) toast(context, t('saved'));
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  /// Tap a row, edit it in a popup, it saves by itself.
  Future<void> editRow(String title, String current, Future<bool> Function(String v) onSave, {TextInputType? kb}) async {
    final c = TextEditingController(text: current);
    String? bad;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(key: const Key('dlg_field'), controller: c, autofocus: true, keyboardType: kb, style: const TextStyle(fontSize: 17)),
          if (bad != null) Padding(padding: const EdgeInsets.only(top: 8), child: Align(alignment: Alignment.centerLeft, child: Text(bad!, style: const TextStyle(color: Color(0xFFB3261E), fontSize: 14)))),
        ]),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('dlg_cancel'), style: const TextStyle(color: mut, fontSize: 16))),
          FilledButton(key: const Key('dlg_save'), style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: ink, minimumSize: const Size(96, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: () async {
            final ok = await onSave(c.text.trim());
            if (ok) { if (ctx.mounted) Navigator.pop(ctx); } else { setD(() => bad = t('checktyped')); }
          }, child: Text(t('save'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
        ],
      )),
    );
  }

  String w10(String x) { final w = x.replaceAll(RegExp(r'\D'), ''); return w.length > 10 ? w.substring(w.length - 10) : w; }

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

  Widget label(String x) => Padding(padding: const EdgeInsets.only(left: 4, bottom: 8, top: 16), child: Text(x, style: const TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w800)));

  bool showPlan = false;

  Future<void> quick(String key, bool v) async {
    final old = key == 'paused' ? paused : notify;
    setState(() { if (key == 'paused') { paused = v; } else { notify = v; } });
    try {
      await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/settings', {key: v});
    } catch (e) {
      if (mounted) { setState(() { if (key == 'paused') { paused = old; } else { notify = old; } }); toast(context, errText(e)); }
    }
  }

  Widget group(List<Widget> rows) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: line)),
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: line, indent: 16, endIndent: 16),
            rows[i],
          ],
        ]),
      );

  Widget swRow(String title, String? sub, bool on, ValueChanged<bool> onChanged, {Color? dot, IconData? icon}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(children: [
          if (dot != null) ...[Container(width: 34, height: 34, alignment: Alignment.center, decoration: BoxDecoration(color: dot.withValues(alpha: 0.14), shape: BoxShape.circle), child: Container(width: 11, height: 11, decoration: BoxDecoration(color: dot, shape: BoxShape.circle))), const SizedBox(width: 12)],
          if (icon != null) ...[Container(width: 34, height: 34, decoration: const BoxDecoration(color: Color(0xFFF1F2EC), shape: BoxShape.circle), child: Icon(icon, size: 19, color: ink)), const SizedBox(width: 12)],
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
            if (sub != null) Text(sub, style: const TextStyle(fontSize: 13, color: mut)),
          ])),
          Switch(value: on, onChanged: onChanged, activeThumbColor: Colors.white, activeTrackColor: ink, inactiveThumbColor: Colors.white, inactiveTrackColor: const Color(0xFFD5D7DB), trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent)),
        ]),
      );

  Widget tapRow(String title, String value, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
          child: Row(children: [
            Expanded(flex: 4, child: Text(title, style: const TextStyle(fontSize: 15, color: mut))),
            Expanded(flex: 5, child: Text(value, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: mut, size: 22),
          ]),
        ),
      );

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
                group([
                  swRow(paused ? t('paused_t') : t('open_t'), paused ? t('paused_s') : t('open_s'), !paused, (v) => quick('paused', !v), dot: paused ? const Color(0xFFE59A1A) : wagreen),
                  swRow(t('notif_t'), notify ? t('notif_on') : t('notif_off'), notify, (v) => quick('notify', v), icon: Icons.notifications_none_rounded),
                ]),
                label(t('details')),
                group([
                  tapRow(t('shopname'), name.text, () => editRow(t('shopname'), name.text, (v) async { if (v.length < 2) return false; patch({'name': v}); return true; })),
                  tapRow(t('wa_short'), wa.text, () => editRow(t('wa_short'), wa.text, (v) async { final w = w10(v); if (!RegExp(r'^[6-9]\d{9}$').hasMatch(w)) return false; patch({'whatsapp': w}); return true; }, kb: TextInputType.phone)),
                  if (delivery) tapRow(t('fee_short'), fee.text, () => editRow(t('fee_short'), fee.text, (v) async { final f = int.tryParse(v.isEmpty ? '0' : v); if (f == null || f < 0) return false; saveFee(f); return true; }, kb: TextInputType.number)),
                  tapRow(t('retdays'), ret.text.isEmpty ? t('none') : ret.text, () => editRow(t('retdays'), ret.text, (v) async { final n = int.tryParse(v.isEmpty ? '0' : v); if (n == null || n < 0 || n > 365) return false; patch({'returns': n > 0 ? '$n days return' : ''}); return true; }, kb: TextInputType.number)),
                  swRow(t('delivery_on'), null, delivery, (v) { if (!v && !pickup) return; setState(() => delivery = v); patch({'delivery': v}); }),
                  swRow(t('pickup_on'), null, pickup, (v) { if (!v && !delivery) return; setState(() => pickup = v); patch({'pickup': v}); }),
                ]),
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

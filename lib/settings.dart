import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'auth.dart';
import 'home.dart';
import 'push.dart';
import 'i18n.dart';
import 'countries.dart';
import 'phone_field.dart';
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
  String? err;
  bool payBad = false; // invalid UPI ref: the field itself is outlined red, no helper text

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
        wa.text = '${a['whatsapp_full'] ?? a['whatsapp'] ?? ''}';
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
    // Show the change and the saved note at once; a failure reloads the real values.
    if (mounted) {
      setState(() {
        if (body['name'] is String) name.text = body['name'] as String;
        if (body['returns'] is String) ret.text = RegExp(r'\d+').firstMatch(body['returns'] as String)?.group(0) ?? '';
        if (body['whatsapp'] is String) wa.text = body['whatsapp'] as String;
      });
      toast(context, t('saved'));
    }
    try {
      await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/settings', body);
      await load();
    } catch (e) {
      if (mounted) { toast(context, errText(e)); await load(); }
    }
  }

  Future<void> saveFee(int f) async {
    if (mounted) { setState(() => fee.text = '$f'); toast(context, t('saved')); }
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
          TextField(key: const Key('dlg_field'), controller: c, autofocus: true, keyboardType: kb, style: const TextStyle(fontSize: 17), onChanged: (_) { if (bad != null) setD(() => bad = null); }, decoration: badFieldDec(bad != null)),
        ]),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('dlg_cancel'), style: const TextStyle(color: mut, fontSize: 16))),
          FilledButton(key: const Key('dlg_save'), style: FilledButton.styleFrom(backgroundColor: acc, foregroundColor: Colors.white, minimumSize: const Size(96, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: () async {
            final ok = await onSave(c.text.trim());
            if (ok) { if (ctx.mounted) Navigator.pop(ctx); } else { setD(() => bad = t('checktyped')); }
          }, child: Text(t('save'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
        ],
      )),
    );
  }

  String shownWa() { final (c, n) = splitStored(wa.text); return n.isEmpty ? '' : '${c.flag} +${c.dial} $n'; }

  Future<void> deleteStore() async {
    final typed = TextEditingController();
    final shopName = name.text.trim();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: const Text('Delete this store?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('This permanently erases:', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('- all products and photos\n- all orders and customers\n- categories, delivery areas and settings\n- notifications and the store link (your shopname.surge.sh page)', style: TextStyle(height: 1.4)),
            const SizedBox(height: 8),
            const Text('It cannot be undone. Your account stays, and you can create a new store afterwards.', style: TextStyle(color: Color(0xFFD82C0D), fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            Text('Type "$shopName" to confirm', style: const TextStyle(fontSize: 13, color: Color(0xFF6D7175))),
            const SizedBox(height: 6),
            TextField(key: const Key('delete_confirm'), controller: typed, onChanged: (_) => setD(() {}), decoration: const InputDecoration(isDense: true, border: OutlineInputBorder())),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('dlg_cancel'), style: const TextStyle(color: mut, fontSize: 16))),
          FilledButton(
            key: const Key('delete_go'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD82C0D), foregroundColor: Colors.white),
            onPressed: typed.text.trim().toLowerCase() == shopName.toLowerCase() && shopName.isNotEmpty ? () => Navigator.pop(ctx, true) : null,
            child: const Text('Delete forever'),
          ),
        ],
      )),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.shop.api.call('POST', '${widget.shop.base}/lite/delete', {'confirm_name': shopName});
    } catch (e) {
      if (mounted) toast(context, errText(e));
      return;
    }
    await Push.stop(widget.shop);
    widget.shop.api.forgetCache();
    if (mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => Gate(widget.shop.api)), (_) => false);
  }

  Future<void> editWa() async {
    final (c0, n0) = splitStored(wa.text);
    final c = TextEditingController(text: n0);
    final cc = ValueNotifier<Country>(c0);
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 6),
        contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
        title: Text(t('wa_short'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        content: SingleChildScrollView(child: PhoneField(controller: c, country: cc, label: '')),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('dlg_cancel'), style: const TextStyle(color: mut, fontSize: 16))),
          FilledButton(key: const Key('dlg_save'), style: FilledButton.styleFrom(backgroundColor: acc, foregroundColor: Colors.white, minimumSize: const Size(96, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: () {
            if (checkNational(cc.value, c.text) != null) { setD(() {}); return; }
            final full = fullNumber(cc.value, c.text);
            setState(() => wa.text = full);
            patch({'whatsapp': full});
            Navigator.pop(ctx);
          }, child: Text(t('save'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
        ],
      )),
    );
  }

  String w10(String x) { final w = x.replaceAll(RegExp(r'\D'), ''); return w.length > 10 ? w.substring(w.length - 10) : w; }

  Future<void> sendRef() async {
    setState(() { busy = true; payBad = false; });
    try {
      await widget.shop.api.call('POST', '${widget.shop.base}/billing/lite-payments', {'upi_ref': ref.text.trim()});
      ref.clear();
      await load();
    } catch (e) {
      if (!mounted) return;
      if (e is ApiError && e.code == 'invalid') { setState(() => payBad = true); } else { toast(context, errText(e)); }
    }
    if (mounted) setState(() => busy = false);
  }

  Widget label(String x) => Padding(padding: const EdgeInsets.only(left: 4, bottom: 8, top: 16), child: Text(x.toUpperCase(), style: const TextStyle(color: mut, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1)));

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
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: softShadow),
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
          if (icon != null) ...[Container(width: 34, height: 34, decoration: const BoxDecoration(color: Color(0xFFF2F2F2), shape: BoxShape.circle), child: Icon(icon, size: 19, color: ink)), const SizedBox(width: 12)],
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
            if (sub != null) Text(sub, style: const TextStyle(fontSize: 13, color: mut)),
          ])),
          Switch(value: on, onChanged: onChanged, activeThumbColor: Colors.white, activeTrackColor: ink, inactiveThumbColor: Colors.white, inactiveTrackColor: const Color(0xFFD5D7DB), trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent)),
        ]),
      );

  Widget tapRow(String title, String value, VoidCallback onTap, {IconData icon = Icons.tune_rounded}) => InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
          child: Row(children: [
            Container(width: 34, height: 34, margin: const EdgeInsets.only(right: 12), decoration: BoxDecoration(color: accSoft, shape: BoxShape.circle), child: Icon(icon, size: 19, color: accDeep)),
            Flexible(flex: 0, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, color: mut))),
            const SizedBox(width: 12),
            Expanded(child: Text(value, textAlign: TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: mut, size: 22),
          ]),
        ),
      );

  Widget toggle(String text, bool v, ValueChanged<bool> on) => Card1(pad: 4, child: SwitchListTile(value: v, onChanged: on, title: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)), activeThumbColor: Colors.white, activeTrackColor: acc));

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
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF3A1B2B), Color(0xFF6B2745)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(20)),
                  child: Row(children: [
                    Container(width: 52, height: 52, alignment: Alignment.center, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFE8739A), Color(0xFFCC4F75)])), child: Text((name.text.trim().isEmpty ? 'S' : name.text.trim().characters.first).toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800))),
                    const SizedBox(width: 14),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                      const SizedBox(height: 2),
                      Text(paused ? 'Orders paused' : 'Accepting orders', style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13)),
                    ])),
                  ]),
                ),
                group([
                  swRow(paused ? t('paused_t') : t('open_t'), paused ? t('paused_s') : t('open_s'), !paused, (v) => quick('paused', !v), dot: paused ? const Color(0xFF5E4200) : wagreen),
                  swRow(t('notif_t'), notify ? t('notif_on') : t('notif_off'), notify, (v) => quick('notify', v), icon: Icons.notifications_none_rounded),
                ]),
                label(t('details')),
                group([
                  tapRow(t('shopname'), name.text, () => editRow(t('shopname'), name.text, (v) async { if (v.length < 2) return false; patch({'name': v}); return true; }), icon: Icons.storefront_outlined),
                  tapRow(t('wa_short'), shownWa(), editWa, icon: Icons.chat_outlined),
                  if (delivery) tapRow(t('fee_short'), fee.text, () => editRow(t('fee_short'), fee.text, (v) async { final f = int.tryParse(v.isEmpty ? '0' : v); if (f == null || f < 0) return false; saveFee(f); return true; }, kb: TextInputType.number), icon: Icons.local_shipping_outlined),
                  tapRow(t('retdays'), ret.text.isEmpty ? t('none') : ret.text, () => editRow(t('retdays'), ret.text, (v) async { final n = int.tryParse(v.isEmpty ? '0' : v); if (n == null || n < 0 || n > 365) return false; patch({'returns': n > 0 ? '$n days return' : ''}); return true; }, kb: TextInputType.number), icon: Icons.assignment_return_outlined),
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
                            TextField(controller: ref, style: const TextStyle(fontSize: 17), onChanged: (_) { if (payBad) setState(() => payBad = false); }, decoration: badFieldDec(payBad, hintText: t('upiref'))),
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
                const SizedBox(height: 28),
                const Padding(padding: EdgeInsets.only(left: 2, bottom: 8), child: Text('Danger zone', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFD82C0D)))),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0xFFFFF4F4), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFFED3D1))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Delete this store', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const Text('Removes the store and everything in it for good. This cannot be undone.', style: TextStyle(fontSize: 13, color: Color(0xFF6D7175))),
                    const SizedBox(height: 12),
                    Big('Delete store', deleteStore, key: const Key('delete_store'), color: Colors.white, fg: const Color(0xFFD82C0D), border: true),
                  ]),
                ),
                const SizedBox(height: 24),
              ]),
      ),
    ]);
  }
}

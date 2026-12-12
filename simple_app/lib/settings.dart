import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'auth.dart';
import 'onboarding.dart';
import 'home.dart';
import 'push.dart';
import 'i18n.dart';
import 'countries.dart';
import 'phone_field.dart';
import 'theme.dart';

/// Tab 4: shop details, delivery, plan and language.

String fmtPlanDate(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  const m = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${d.day} ${m[d.month - 1]}';
}

String planStatusText(Map plan) {
  switch ('${plan['state']}') {
    case 'pending':
      return 'No plan yet';
    case 'trial':
      return 'Free trial, ${plan['days_left']} ${t('daysleft')}';
    case 'active':
      return (int.tryParse('${plan['days_left']}') ?? 0) > 0
          ? 'Active, ${plan['days_left']} ${t('daysleft')}'
          : 'Active';
    case 'past_due':
      return 'Payment failed';
    case 'expired':
      return t('expired');
    default:
      return t('freeacct');
  }
}

class SettingsTab extends StatefulWidget {
  const SettingsTab(this.shop, {super.key});
  final Shop shop;
  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final name = TextEditingController(),
      wa = TextEditingController(),
      fee = TextEditingController(),
      ref = TextEditingController(),
      ret = TextEditingController(),
      foot = TextEditingController();
  Map? set, ov;
  bool delivery = true,
      pickup = true,
      busy = false,
      loaded = false,
      paused = false,
      notify = true;
  String? err;
  bool payBad = false; // invalid UPI ref: the field itself is outlined red, no helper text

  @override
  void initState() {
    super.initState();
    load();
    // The same 30-second tick the other tabs use, so a failed load here recovers on its own too.
    widget.shop.tick.addListener(load);
  }

  @override
  void dispose() {
    widget.shop.tick.removeListener(load);
    super.dispose();
  }

  Future<void> load() async {
    try {
      final both = await Future.wait([
        widget.shop.api.call('GET', '${widget.shop.base}/lite/settings'),
        widget.shop.api.call('GET', '${widget.shop.base}/lite'),
      ]);
      final a = both[0] as Map, b = both[1] as Map;
      if (!mounted) return;
      setState(() {
        set = a;
        ov = b;
        loaded = true;
        err = null;
        name.text = '${a['name']}';
        if (name.text.trim().isNotEmpty) widget.shop.name = name.text;
        wa.text = '${a['whatsapp_full'] ?? a['whatsapp'] ?? ''}';
        delivery = a['delivery'] == true;
        pickup = a['pickup'] == true;
        ret.text =
            RegExp(r'\d+').firstMatch('${a['returns'] ?? ''}')?.group(0) ?? '';
        foot.text = '${a['footer_note'] ?? ''}';
        paused = a['paused'] == true;
        notify = a['notify'] != false;
        final z = (a['zones'] as List?) ?? [];
        fee.text = z.isEmpty
            ? '0'
            : '${((z.first as Map)['fee_paise'] as num) ~/ 100}';
      });
    } catch (e) {
      if (mounted) setState(() => err = errText(e));
    }
  }

  Future<void> patch(Map<String, dynamic> body) async {
    // Show the change and the saved note at once; a failure reloads the real values.
    if (mounted) {
      setState(() {
        if (body['name'] is String) {
          name.text = body['name'] as String;
          widget.shop.name = name.text;
        }
        if (body['returns'] is String)
          ret.text =
              RegExp(r'\d+').firstMatch(body['returns'] as String)?.group(0) ??
              '';
        if (body['footer_note'] is String)
          foot.text = body['footer_note'] as String;
        if (body['whatsapp'] is String) wa.text = body['whatsapp'] as String;
      });
      toast(context, t('saved'));
    }
    try {
      await widget.shop.api.call(
        'PATCH',
        '${widget.shop.base}/lite/settings',
        body,
      );
      await load();
    } catch (e) {
      if (mounted) {
        toast(context, errText(e));
        await load();
      }
    }
  }

  Future<void> saveFee(int f) async {
    if (mounted) {
      setState(() => fee.text = '$f');
      toast(context, t('saved'));
    }
    try {
      final z = (set?['zones'] as List?) ?? [];
      if (z.isEmpty) {
        await widget.shop.api.call('POST', '${widget.shop.base}/lite/zones', {
          'name': 'Delivery',
          'fee_paise': f * 100,
        });
      } else {
        await widget.shop.api.call(
          'PATCH',
          '${widget.shop.base}/lite/zones/${(z.first as Map)['id']}',
          {'fee_paise': f * 100},
        );
      }
      await load();
      if (mounted) toast(context, t('saved'));
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  /// Tap a row, edit it in a popup, it saves by itself.
  Future<void> editRow(
    String title,
    String current,
    Future<bool> Function(String v) onSave, {
    TextInputType? kb,
  }) async {
    final c = TextEditingController(text: current);
    String? bad;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kRadiusCard),
          ),
          title: Text(title, style: TxStyles.h2),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('dlg_field'),
                controller: c,
                autofocus: true,
                keyboardType: kb,
                style: TxStyles.h3,
                onChanged: (_) {
                  if (bad != null) setD(() => bad = null);
                },
                decoration: badFieldDec(bad != null),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                t('dlg_cancel'),
                style: const TextStyle(color: mut, fontSize: Tx.h3),
              ),
            ),
            FilledButton(
              key: const Key('dlg_save'),
              style: FilledButton.styleFrom(
                backgroundColor: acc,
                foregroundColor: Colors.white,
                minimumSize: const Size(96, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(kRadiusBtn),
                ),
              ),
              onPressed: () async {
                final ok = await onSave(c.text.trim());
                if (ok) {
                  if (ctx.mounted) Navigator.pop(ctx);
                } else {
                  setD(() => bad = t('checktyped'));
                }
              },
              child: Text(
                t('save'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: Tx.h3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String shownWa() {
    final (c, n) = splitStored(wa.text);
    return n.isEmpty ? '' : '${c.flag} +${c.dial} $n';
  }

  Future<void> deleteStore() async {
    final typed = TextEditingController();
    final shopName = name.text.trim();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kRadiusCard),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          title: const Text('Delete this store?', style: TxStyles.h2),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This permanently erases:',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                for (final l in const [
                  'All products and photos',
                  'All orders and customers',
                  'Categories, delivery areas and settings',
                  'Notifications and the store link (your shopname.surge.sh page)',
                ])
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 7, right: 10),
                          child: Container(
                            width: 4,
                            height: 4,
                            decoration: const BoxDecoration(
                              color: mut,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(l, style: const TextStyle(height: 1.4)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                // Red means the consequence, once. The reassurance reads as ordinary text.
                const Text(
                  'It cannot be undone.',
                  style: TextStyle(
                    color: Color(0xFF8E0B21),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Your account stays, and you can create a new store afterwards.',
                  style: TextStyle(color: mut, height: 1.4),
                ),
                const SizedBox(height: 16),
                Text(
                  'Type "$shopName" to confirm',
                  style: const TextStyle(
                    fontSize: Tx.sm,
                    color: Color(0xFF616161),
                  ),
                ),
                const SizedBox(height: 4),
                TextField(
                  key: const Key('delete_confirm'),
                  controller: typed,
                  onChanged: (_) => setD(() {}),
                  decoration: const InputDecoration(isDense: true),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                t('dlg_cancel'),
                style: const TextStyle(color: mut, fontSize: Tx.h3),
              ),
            ),
            FilledButton(
              key: const Key('delete_go'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8E0B21),
                foregroundColor: Colors.white,
              ),
              onPressed:
                  typed.text.trim().toLowerCase() == shopName.toLowerCase() &&
                      shopName.isNotEmpty
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: const Text('Delete forever'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    // Instant: leave the screen now, the delete runs behind it. If the server says no, the store comes back with a message.
    final shop = widget.shop;
    final job = () async {
      try {
        await shop.api.call('POST', '${shop.base}/lite/delete', {
          'confirm_name': shopName,
        });
        await Push.stop(shop);
        shop.api.forgetCache();
        return null as String?;
      } catch (e) {
        return 'Could not delete the store: ${errText(e)}';
      }
    }();
    shop.api.pendingDelete = job.then((_) {});
    shop.api.forgetCache();
    if (mounted)
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => Gate(shop.api, deleting: job)),
        (_) => false,
      );
  }

  Future<void> editWa() async {
    final (c0, n0) = splitStored(wa.text);
    final c = TextEditingController(text: n0);
    final cc = ValueNotifier<Country>(c0);
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kRadiusCard),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 24,
          ),
          titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 6),
          contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          title: Text(t('wa_short'), style: TxStyles.h2),
          content: SingleChildScrollView(
            child: PhoneField(controller: c, country: cc, label: ''),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                t('dlg_cancel'),
                style: const TextStyle(color: mut, fontSize: Tx.h3),
              ),
            ),
            FilledButton(
              key: const Key('dlg_save'),
              style: FilledButton.styleFrom(
                backgroundColor: acc,
                foregroundColor: Colors.white,
                minimumSize: const Size(96, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(kRadiusBtn),
                ),
              ),
              onPressed: () {
                if (checkNational(cc.value, c.text) != null) {
                  setD(() {});
                  return;
                }
                final full = fullNumber(cc.value, c.text);
                setState(() => wa.text = full);
                patch({'whatsapp': full});
                Navigator.pop(ctx);
              },
              child: Text(
                t('save'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: Tx.h3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String w10(String x) {
    final w = x.replaceAll(RegExp(r'\D'), '');
    return w.length > 10 ? w.substring(w.length - 10) : w;
  }

  Future<void> sendRef() async {
    setState(() {
      busy = true;
      payBad = false;
    });
    try {
      await widget.shop.api.call(
        'POST',
        '${widget.shop.base}/billing/lite-payments',
        {'upi_ref': ref.text.trim()},
      );
      ref.clear();
      await load();
    } catch (e) {
      if (!mounted) return;
      if (e is ApiError && e.code == 'invalid') {
        setState(() => payBad = true);
      } else {
        toast(context, errText(e));
      }
    }
    if (mounted) setState(() => busy = false);
  }

  Widget label(String x) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8, top: 16),
    child: Text(
      x,
      style: const TextStyle(
        color: ink,
        fontSize: Tx.h2,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  bool showPlan = false;

  Future<void> quick(String key, bool v) async {
    final old = key == 'paused' ? paused : notify;
    setState(() {
      if (key == 'paused') {
        paused = v;
      } else {
        notify = v;
      }
    });
    try {
      await widget.shop.api.call('PATCH', '${widget.shop.base}/lite/settings', {
        key: v,
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          if (key == 'paused') {
            paused = old;
          } else {
            notify = old;
          }
        });
        toast(context, errText(e));
      }
    }
  }

  Widget group(List<Widget> rows) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(kRadiusCard),
      border: Border.all(color: line),
    ),
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0)
            const Divider(
              height: 1,
              thickness: 1,
              color: line,
              indent: 16,
              endIndent: 16,
            ),
          rows[i],
        ],
      ],
    ),
  );

  /// [hero] makes one row the thing the eye lands on first: the shop's own open or closed
  /// state at heading size, instead of a toggle that looks like every other toggle.
  Widget swRow(
    String title,
    String? sub,
    bool on,
    ValueChanged<bool> onChanged, {
    Color? dot,
    IconData? icon,
    bool hero = false,
  }) => Padding(
    padding: hero
        ? const EdgeInsets.fromLTRB(20, 18, 12, 18)
        : const EdgeInsets.fromLTRB(16, 8, 8, 8),
    child: Row(
      children: [
        if (dot != null) ...[
          Container(
            width: hero ? 44 : 34,
            height: hero ? 44 : 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: dot.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Container(
              width: hero ? 15 : 11,
              height: hero ? 15 : 11,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
          ),
          SizedBox(width: hero ? 14 : 12),
        ],
        if (icon != null) ...[
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: Color(0xFFF3F3F3),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 19, color: ink),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: (hero ? TxStyles.h2 : TxStyles.h3).copyWith(color: ink),
              ),
              if (sub != null)
                Text(
                  sub,
                  style: hero
                      ? TxStyles.sm.copyWith(color: mut)
                      : const TextStyle(fontSize: Tx.sm, color: mut),
                ),
            ],
          ),
        ),
        Switch(
          value: on,
          onChanged: tapped(onChanged),
          activeThumbColor: Colors.white,
          activeTrackColor: ink,
          inactiveThumbColor: Colors.white,
          inactiveTrackColor: const Color(0xFFCCCCCC),
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ],
    ),
  );

  static const _rowValue = TxStyles.h3;
  static final _rowTitle = TxStyles.body.copyWith(color: mut);

  /// Label and value share one line while the value fits; a value that would wrap takes
  /// its own line under the label, left aligned, so nothing wraps under the chevron.
  Widget tapRow(String title, String value, VoidCallback onTap,
          {int maxLines = 1}) =>
      InkWell(
    borderRadius: BorderRadius.circular(kRadiusCard),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      // One line by default. A value too long for the row truncates rather than stacking the
      // label above it, so every row in this list is the same height at every width and the
      // chevron stays put. The whole value is in the editor the row opens. The storefront
      // note is the one exception: it is a sentence, so it gets two lines before it cuts.
      child: Row(
        // Top-align: a two-line value (the storefront note) must not leave the label
        // reading as part of its second line.
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            flex: 0,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _rowTitle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              style: _rowValue,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_outlined, color: mut, size: 22),
        ],
      ),
    ),
  );

  Widget toggle(String text, bool v, ValueChanged<bool> on) => Card1(
    pad: 4,
    child: SwitchListTile(
      value: v,
      onChanged: tapped(on),
      title: Text(text, style: TxStyles.h3),
      activeThumbColor: Colors.white,
      activeTrackColor: acc,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final plan = ov?['plan'] as Map?, pay = ov?['pay'] as Map?;
    final pending = ((ov?['payments'] as List?) ?? []).any(
      (p) => (p as Map)['status'] == 'pending',
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: 30),
      children: [
        ValueListenableBuilder<String>(
          valueListenable: lang,
          builder: (_, v, _) => TabHead(
            t('settings'),
            lang: v,
            onLang: (c) => setLang(widget.shop.api, c),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: !loaded
              ? (err == null
                    ? const SkeletonGroups()
                    : ErrorState(label: t('retry'), onRetry: load))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    group([
                      // The screen's first object is the shop itself: its name, whether it is taking
                      // orders, and the switch that decides it. A seller opening Settings sees what
                      // state the shop is in before he sees any control.
                      swRow(
                        name.text.trim().isEmpty
                            ? t('settings')
                            : name.text.trim(),
                        paused
                            ? 'Closed - not taking orders'
                            : 'Open - taking orders',
                        !paused,
                        (v) => quick('paused', !v),
                        dot: paused ? const Color(0xFF5E4200) : wagreen,
                        hero: true,
                      ),
                      swRow(
                        t('notif_t'),
                        notify ? t('notif_on') : t('notif_off'),
                        notify,
                        (v) => quick('notify', v),
                        icon: Icons.notifications_none_outlined,
                      ),
                    ]),
                    label(t('details')),
                    group([
                      tapRow(
                        t('shopname'),
                        name.text,
                        () => editRow(t('shopname'), name.text, (v) async {
                          if (v.length < 2) return false;
                          patch({'name': v});
                          return true;
                        }),
                      ),
                      tapRow(t('wa_short'), shownWa(), editWa),
                      if (delivery)
                        tapRow(
                          t('fee_short'),
                          fee.text,
                          () => editRow(t('fee_short'), fee.text, (v) async {
                            final f = int.tryParse(v.isEmpty ? '0' : v);
                            if (f == null || f < 0) return false;
                            saveFee(f);
                            return true;
                          }, kb: TextInputType.number),
                        ),
                      tapRow(
                        t('retdays'),
                        ret.text.isEmpty ? t('none') : ret.text,
                        () => editRow(t('retdays'), ret.text, (v) async {
                          final n = int.tryParse(v.isEmpty ? '0' : v);
                          if (n == null || n < 0 || n > 365) return false;
                          patch({'returns': n > 0 ? (n == 1 ? '1 day return' : '$n days return') : ''});
                          return true;
                        }, kb: TextInputType.number),
                      ),
                      tapRow(
                        t('footernote'),
                        foot.text.isEmpty
                            ? 'Careful packaging & delivery'
                            : foot.text,
                        () => editRow(t('footernote'), foot.text, (v) async {
                          if (v.length > 120) return false;
                          patch({'footer_note': v});
                          return true;
                        }),
                        maxLines: 2,
                      ),
                      swRow(t('delivery_on'), null, delivery, (v) {
                        if (!v && !pickup) return;
                        setState(() => delivery = v);
                        patch({'delivery': v});
                      }),
                      swRow(t('pickup_on'), null, pickup, (v) {
                        if (!v && !delivery) return;
                        setState(() => pickup = v);
                        patch({'pickup': v});
                      }),
                    ]),
                    if (plan != null) ...[
                      label(t('plan')),
                      Card1(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    planStatusText(plan),
                                    style: TxStyles.h3,
                                  ),
                                ),
                                // Only offer the toggle when there is something behind it: a store with no UPI id set up
                                // used to get a "Plans" button that flipped a flag and revealed nothing at all.
                                if (plan['state'] == 'trial' &&
                                    plan['subscribe'] != true &&
                                    pay != null &&
                                    '${pay['upi_id']}'.isNotEmpty)
                                  TextButton(
                                    // Same as Cancel order: 44 dp of touch, the label unchanged.
                                    style: TextButton.styleFrom(tapTargetSize: MaterialTapTargetSize.padded, minimumSize: const Size(0, 44)),
                                    onPressed: () =>
                                        setState(() => showPlan = !showPlan),
                                    child: Text(
                                      t('upgrade'),
                                      style: const TextStyle(color: mut),
                                    ),
                                  ),
                              ],
                            ),
                            if ('${plan['cancel_at_period_end']}' == 'true')
                              const Padding(
                                padding: EdgeInsets.only(top: 4),
                                child: Text(
                                  'Cancelled. No more payments will be taken.',
                                  style: TextStyle(fontSize: Tx.sm, color: mut),
                                ),
                              ),
                            if (plan['state'] == 'expired' || showPlan) ...[
                              const SizedBox(height: 12),
                              if (pay != null &&
                                  '${pay['upi_id']}'.isNotEmpty) ...[
                                Text(
                                  // The plan price comes from the shop's own configuration, never a typed-in number.
                                  widget.shop.priceRupees != null
                                      ? 'Pay Rs ${widget.shop.priceRupees} by UPI, then send the reference number'
                                      : t('payupi'),
                                  style: const TextStyle(
                                    color: mut,
                                    fontSize: Tx.body,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SelectableText(
                                        '${pay['upi_id']}${'${pay['payee']}'.isEmpty ? '' : '  (${pay['payee']})'}',
                                        style: TxStyles.h3,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () async {
                                        await Clipboard.setData(
                                          ClipboardData(
                                            text: '${pay['upi_id']}',
                                          ),
                                        );
                                        if (context.mounted)
                                          toast(context, t('copied'));
                                      },
                                      icon: const Icon(Icons.copy_outlined),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (pending)
                                  Text(
                                    t('pending'),
                                    style: const TextStyle(
                                      color: mut,
                                      fontSize: Tx.body,
                                    ),
                                  )
                                else ...[
                                  TextField(
                                    controller: ref,
                                    style: TxStyles.h3,
                                    onChanged: (_) {
                                      if (payBad)
                                        setState(() => payBad = false);
                                    },
                                    decoration: badFieldDec(
                                      payBad,
                                      hintText: t('upiref'),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Big(t('sendref'), sendRef, busy: busy),
                                ],
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Big(
                      t('logout'),
                      () async {
                        await Push.stop(widget.shop);
                        await widget.shop.api.logout();
                        if (context.mounted)
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (_) => OnboardingScreen(
                                widget.shop.api,
                                startSignin: true,
                              ),
                            ),
                            (_) => false,
                          );
                      },
                      color: Colors.white,
                      border: true,
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        'Danger zone',
                        style: TxStyles.h2.copyWith(
                          color: const Color(0xFF8E0B21),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(16),
                      // No pink fill: the rarest, most destructive control was the loudest surface on
                      // the page. Red now sits on the heading and the action, and a hairline holds the
                      // block together, so the operating switches above stay the primary thing.
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(kRadiusCard),
                        border: Border.all(color: const Color(0xFFEFD3D7)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Delete this store',
                            style: TextStyle(
                              fontSize: Tx.body,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Removes the store and everything in it for good. This cannot be undone.',
                            style: TextStyle(fontSize: Tx.sm, color: mut),
                          ),
                          const SizedBox(height: 12),
                          Big(
                            'Delete store',
                            deleteStore,
                            key: const Key('delete_store'),
                            color: Colors.white,
                            fg: const Color(0xFF8E0B21),
                            border: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
        ),
      ],
    );
  }
}

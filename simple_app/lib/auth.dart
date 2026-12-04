import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'home.dart';
import 'i18n.dart';
import 'theme.dart';

void setLang(Api api, String v) {
  lang.value = v;
  api.write('lang', v);
}

/// Sign up (4 fields) or sign in.
class AuthScreen extends StatefulWidget {
  const AuthScreen(this.api, {super.key, this.createOnly = false});
  final Api api;
  final bool createOnly; // signed in but no shop yet
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final name = TextEditingController(), wa = TextEditingController(), email = TextEditingController(), pw = TextEditingController();
  bool signin = false, busy = false, show = false;
  String? err;

  Future<void> go() async {
    final n = name.text.trim(), w = wa.text.replaceAll(RegExp(r'\D'), '');
    final w10 = w.length > 10 ? w.substring(w.length - 10) : w;
    final e = email.text.trim(), p = pw.text;
    if (!signin && n.length < 2) { setState(() => err = '${t('shopname')}?'); return; }
    if (!signin && !RegExp(r'^[6-9]\d{9}$').hasMatch(w10)) { setState(() => err = '${t('wanumber')}: 10'); return; }
    if (!widget.createOnly && (!e.contains('@') || p.length < 8)) { setState(() => err = '${t('email')} / ${t('password')} (8+)'); return; }
    setState(() { busy = true; err = null; });
    try {
      if (!widget.createOnly) {
        if (signin) { await widget.api.login(e, p); } else {
          try { await widget.api.register(e, p); } on ApiError catch (x) {
            if (x.code != 'email_taken') rethrow;
            await widget.api.login(e, p); // same person finishing an earlier try
          }
        }
      }
      if (!signin) {
        try { await widget.api.call('POST', '/v1/lite/stores', {'name': n, 'whatsapp': w10}); } on ApiError catch (x) {
          if (x.code != 'already_has_store') rethrow;
        }
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => Gate(widget.api)), (_) => false);
    } catch (x) {
      if (mounted) setState(() { err = errText(x); busy = false; });
    }
  }

  Widget field(String label, TextEditingController c, {TextInputType? kb, bool secret = false, String? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(left: 4, bottom: 6), child: Text(label, style: const TextStyle(color: mut, fontSize: 14))),
          TextField(controller: c, keyboardType: kb, obscureText: secret && !show, style: const TextStyle(fontSize: 17), decoration: InputDecoration(hintText: hint),
              autocorrect: false, enableSuggestions: !secret),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 30), children: [
            Row(children: [
              Expanded(child: Text(signin ? t('signin') : t('start'), style: Theme.of(context).textTheme.headlineMedium)),
              ValueListenableBuilder<String>(valueListenable: lang, builder: (_, v, _) => LangSwitch(value: v, onChanged: (c) => setLang(widget.api, c))),
            ]),
            if (!signin) Padding(padding: const EdgeInsets.only(top: 6, bottom: 18), child: Text(t('startsub'), style: const TextStyle(color: mut, fontSize: 16))) else const SizedBox(height: 22),
            if (!signin) field(t('shopname'), name, hint: 'Kalpetta Threads'),
            if (!signin) field(t('wanumber'), wa, kb: TextInputType.phone, hint: '98765 43210'),
            if (!widget.createOnly) field(t('email'), email, kb: TextInputType.emailAddress, hint: 'you@example.com'),
            if (!widget.createOnly) field(t('password'), pw, secret: true),
            if (err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(err!, style: const TextStyle(color: Color(0xFFB3261E), fontSize: 15))),
            const SizedBox(height: 6),
            Big(signin ? t('signin') : t('create'), go, busy: busy),
            if (!signin) Padding(padding: const EdgeInsets.only(top: 14), child: Center(child: Text(t('trial'), style: const TextStyle(color: mut)))),
            if (!widget.createOnly)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextButton(
                  onPressed: () => setState(() { signin = !signin; err = null; }),
                  child: Text(signin ? t('newshop') : t('haveshop'), style: const TextStyle(fontSize: 16, color: ink, decoration: TextDecoration.underline)),
                ),
              ),
          ]),
        ),
      );
}

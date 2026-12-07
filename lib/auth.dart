import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'home.dart';
import 'i18n.dart';
import 'theme.dart';
import 'countries.dart';
import 'phone_field.dart';

void setLang(Api api, String v) {
  lang.value = v;
  api.write('lang', v);
}

const _googleWebClient = '145145962264-c7vl53hulgosqlgog835iq5g1gdn9793.apps.googleusercontent.com';
bool _gInit = false;

/// Google account picker, then the server checks the token. Throws GoogleSignInException (canceled when the user backs out).
Future<void> googleLogin(Api api) async {
  if (!_gInit) { await GoogleSignIn.instance.initialize(serverClientId: _googleWebClient); _gInit = true; }
  final acc = await GoogleSignIn.instance.authenticate();
  final tok = acc.authentication.idToken;
  if (tok == null) throw StateError('no token');
  await api.loginGoogle(tok);
}

/// Sign up (4 fields) or sign in.
class AuthScreen extends StatefulWidget {
  const AuthScreen(this.api, {super.key, this.createOnly = false, this.startSignin = false});
  final bool startSignin;
  final Api api;
  final bool createOnly; // signed in but no shop yet
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final name = TextEditingController(), wa = TextEditingController(), email = TextEditingController(), pw = TextEditingController();
  final waCountry = ValueNotifier<Country>(countryOf('IN'));
  late bool signin = widget.startSignin;
  bool busy = false, gbusy = false, show = false;
  String? err;

  Future<void> google() async {
    if (busy || gbusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { gbusy = true; err = null; });
    try {
      await googleLogin(widget.api);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => Gate(widget.api)), (_) => false);
    } on GoogleSignInException catch (x) {
      if (mounted) setState(() { gbusy = false; err = x.code == GoogleSignInExceptionCode.canceled ? null : 'Google sign-in did not work. Try again.'; });
    } catch (x) {
      if (mounted) setState(() { err = errText(x); gbusy = false; });
    }
  }

  Future<void> go() async {
    if (busy || gbusy) return;
    final n = name.text.trim();
    final w10 = fullNumber(waCountry.value, wa.text);
    final e = email.text.trim(), p = pw.text;
    if (!signin && n.length < 2) { setState(() => err = '${t('shopname')}?'); return; }
    if (!signin) { final bad = checkNational(waCountry.value, wa.text); if (bad != null) { setState(() => err = bad); return; } }
    if (!widget.createOnly && (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(e) || p.isEmpty || (!signin && p.length < 10))) { setState(() => err = signin ? '${t('email')} / ${t('password')}' : '${t('email')} / ${t('password')} (10+)'); return; }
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
            Container(
              margin: const EdgeInsets.only(bottom: 18),
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF3A1B2B), Color(0xFF6B2745)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
              child: Row(children: [
                Container(width: 46, height: 46, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFE8739A), Color(0xFFCC4F75)])), child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 24)),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(signin ? t('signin') : t('start'), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                  if (!signin) Padding(padding: const EdgeInsets.only(top: 2), child: Text(t('startsub'), style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 14))),
                ])),
              ]),
            ),
            if (!signin) field(t('shopname'), name),
            if (!signin) Padding(padding: const EdgeInsets.only(bottom: 14), child: PhoneField(controller: wa, country: waCountry, label: t('wanumber'))),
            if (!widget.createOnly) field(t('email'), email, kb: TextInputType.emailAddress),
            if (!widget.createOnly) field(t('password'), pw, secret: true),
            if (err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(err!, style: const TextStyle(color: Color(0xFF8E0B21), fontSize: 15))),
            const SizedBox(height: 6),
            Big(signin ? t('signin') : t('create'), go, busy: busy),
            if (!widget.createOnly) ...[
              const SizedBox(height: 12),
              Row(children: const [Expanded(child: Divider(color: line)), Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('or', style: TextStyle(color: mut, fontSize: 14))), Expanded(child: Divider(color: line))]),
              const SizedBox(height: 12),
              Big('Continue with Google', google, color: Colors.white, border: true, busy: gbusy, icon: Icons.account_circle_outlined),
            ],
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

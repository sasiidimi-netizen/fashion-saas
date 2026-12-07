import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'api.dart';
import 'auth.dart';
import 'home.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'i18n.dart';
import 'countries.dart';
import 'phone_field.dart';

// Onboarding palette (option B: pink accent on Polaris base). LIVE pill stays green.
const _bg = Color(0xFFF1F1F1);
const _ink = Color(0xFF212121);
const _mut = Color(0xFF4A4A4A);
const _faint = Color(0xFF666666);
const _line = Color(0xFFD6D6D6);
const _pink = Color(0xFFCC4F75);
const _grn = Color(0xFF008060);
const _red = Color(0xFF8E0B21);

TextStyle _ts(double s, FontWeight w, Color c, {double h = 1.3, double ls = 0}) =>
    TextStyle(fontFamily: 'Manrope', fontSize: s, fontWeight: w, color: c, height: h, letterSpacing: ls);

/// First-run onboarding: welcome, problem, how it works, real email auth, shop setup, done.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen(this.api, {super.key, this.startSignin = false, this.shopOnly = false});
  final Api api;
  final bool startSignin; // open on the sign-in form
  final bool shopOnly; // signed in, no shop yet: only the shop step
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with TickerProviderStateMixin {
  int dir = 1; // 1 = moving forward, -1 = stepping back (drives the transition feel)
  late final AnimationController entrance = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  late final AnimationController pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  late int page = widget.shopOnly ? 4 : widget.startSignin ? 3 : 0;

  // page 3 (auth)
  final email = TextEditingController(), pw = TextEditingController();
  late bool signin = widget.startSignin;
  bool authBusy = false, gBusy = false, showPw = false;
  final emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
  String? authErr;
  bool otpMode = false, otpBusy = false;
  int otpCool = 0;
  Timer? otpTimer;
  final otpCtl = TextEditingController();

  // page 4 (shop)
  final shopName = TextEditingController(), wa = TextEditingController();
  final waCountry = ValueNotifier<Country>(countryOf('IN'));
  bool shopBusy = false;
  String? shopErr;

  @override
  void dispose() {
    otpTimer?.cancel(); otpCtl.dispose();
    entrance.dispose(); pulse.dispose();
    email.dispose(); pw.dispose(); shopName.dispose(); wa.dispose();
    super.dispose();
  }

  void goPage(int p) {
    if (p == page) return;
    setState(() { dir = p > page ? 1 : -1; page = p; });
    entrance.forward(from: 0);
  }

  void done() {
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => Gate(widget.api)), (_) => false);
  }

  Future<void> authGo() async {
    if (authBusy || gBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final e = email.text.trim(), p = pw.text;
    if (!emailRe.hasMatch(e)) { setState(() => authErr = 'Enter a valid email address.'); return; }
    if (p.isEmpty) { setState(() => authErr = 'Enter your password.'); return; }
    if (!signin && p.length < 10) { setState(() => authErr = 'Password must be at least 10 characters.'); return; }
    setState(() { authBusy = true; authErr = null; });
    try {
      if (signin) {
        await widget.api.login(e, p);
        if (!mounted) return;
        done();
        return;
      }
      try {
        await widget.api.otpSend(e);
      } on ApiError catch (x) {
        if (x.code == 'email_taken') {
          await widget.api.login(e, p); // same person finishing an earlier try
          if (!mounted) return;
          final has = (((await widget.api.call('GET', '/v1/stores') as Map)['stores'] as List?) ?? const []).isNotEmpty;
          if (!mounted) return;
          if (has) { done(); return; } // already has a shop: straight to home
          setState(() => authBusy = false);
          goPage(4);
          return;
        }
        if (x.code != 'otp_unavailable') rethrow;
        await widget.api.register(e, p); // server not asking for a code
        if (!mounted) return;
        setState(() => authBusy = false);
        goPage(4);
        return;
      }
      if (!mounted) return;
      otpCtl.clear();
      setState(() { authBusy = false; otpMode = true; });
      startCool(45);
    } catch (x) {
      if (mounted) setState(() { authErr = signin && x is ApiError && x.code == 'bad_credentials' ? 'No account found for this email, or the password is wrong. Check it, or create an account.' : errText(x); authBusy = false; });
    }
  }

  void startCool(int n) {
    otpTimer?.cancel();
    setState(() => otpCool = n);
    otpTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() { otpCool--; if (otpCool <= 0) { otpCool = 0; t.cancel(); } });
    });
  }

  Future<void> otpResend() async {
    if (otpCool > 0 || otpBusy) return;
    setState(() { otpBusy = true; authErr = null; });
    try {
      await widget.api.otpSend(email.text.trim());
      if (!mounted) return;
      setState(() => otpBusy = false);
      startCool(45);
    } catch (x) {
      if (mounted) setState(() { authErr = errText(x); otpBusy = false; });
    }
  }

  Future<void> otpGo() async {
    if (otpBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final c = otpCtl.text.trim();
    if (c.length != 6) { setState(() => authErr = 'Enter the 6-digit code from your email.'); return; }
    setState(() { otpBusy = true; authErr = null; });
    try {
      await widget.api.register(email.text.trim(), pw.text, otp: c);
      if (!mounted) return;
      otpTimer?.cancel();
      setState(() { otpBusy = false; otpMode = false; });
      goPage(4);
    } catch (x) {
      if (mounted) setState(() { authErr = errText(x); otpBusy = false; });
    }
  }

  Widget otpView() => ListView(padding: EdgeInsets.zero, keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
        const SizedBox(height: 14), dots(2, 3),
        const SizedBox(height: 60),
        st(0, head('Check your email', 'We sent a 6-digit code to ${email.text.trim()}.')),
        const SizedBox(height: 26),
        st(1, Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(left: 2, bottom: 7), child: Text('Code', style: _ts(13, FontWeight.w700, _ink))),
            TextField(
              key: const Key('otp_field'), controller: otpCtl, keyboardType: TextInputType.number, textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.oneTimeCode], onSubmitted: (_) => otpGo(),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              onChanged: (v) { if (v.length == 6) otpGo(); },
              style: _ts(22, FontWeight.w800, _ink, ls: 6),
              decoration: InputDecoration(
                filled: true, fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _line)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _pink, width: 1.4)),
              ),
            ),
          ]),
        )),
        errLine(authErr),
        const SizedBox(height: 6),
        cta('Verify', otpGo, busy: otpBusy),
        Center(child: GestureDetector(
          key: const Key('otp_resend'),
          behavior: HitTestBehavior.opaque,
          onTap: otpCool > 0 || otpBusy ? null : otpResend,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14), child: Text(otpCool > 0 ? 'Resend code in ${otpCool}s' : 'Resend code',
              textAlign: TextAlign.center, style: _ts(13.5, FontWeight.w700, otpCool > 0 ? _mut : _pink))),
        )),
        Center(child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: otpBusy ? null : () { otpTimer?.cancel(); setState(() { otpMode = false; authErr = null; }); },
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10), child: Text('Change email', textAlign: TextAlign.center, style: _ts(13, FontWeight.w600, _mut))),
        )),
      ]);

  Future<void> googleGo() async {
    if (authBusy || gBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { gBusy = true; authErr = null; });
    try {
      await googleLogin(widget.api);
      if (!mounted) return;
      done();
    } on GoogleSignInException catch (x) {
      if (mounted) setState(() { gBusy = false; authErr = x.code == GoogleSignInExceptionCode.canceled ? null : 'Google sign-in did not work. Try again.'; });
    } catch (x) {
      if (mounted) setState(() { authErr = errText(x); authBusy = false; gBusy = false; });
    }
  }

  Widget googleBtn() => Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
        child: pressable(authBusy || gBusy ? null : googleGo, Container(
          width: double.infinity, height: 56,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _line, width: 1.4)),
          child: Center(child: gBusy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: _pink))
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.account_circle_outlined, size: 22, color: _ink), const SizedBox(width: 10),
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('Continue with Google', maxLines: 1, style: _ts(16, FontWeight.w700, _ink)))),
                ])),
        )),
      );

  Future<void> shopGo() async {
    final n = shopName.text.trim();
    final bad = checkNational(waCountry.value, wa.text);
    final w10 = fullNumber(waCountry.value, wa.text);
    if (n.length < 2) { setState(() => shopErr = 'Enter your shop name.'); return; }
    if (bad != null) { setState(() => shopErr = bad); return; }
    setState(() { shopBusy = true; shopErr = null; });
    try {
      try {
        await widget.api.call('POST', '/v1/lite/stores', {'name': n, 'whatsapp': w10});
      } on ApiError catch (x) {
        if (x.code != 'already_has_store') rethrow;
      }
      if (!mounted) return;
      setState(() => shopBusy = false);
      goPage(5);
    } catch (x) {
      if (mounted) setState(() { shopErr = errText(x); shopBusy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        // Android back steps one page at a time; only the first page lets the app close.
        canPop: page == 0 && !authBusy && !gBusy && !shopBusy && !otpMode,
        onPopInvokedWithResult: (didPop, _) { if (!didPop && page == 3 && otpMode && !otpBusy) { otpTimer?.cancel(); setState(() { otpMode = false; authErr = null; }); return; } if (!didPop && page > 0 && !(widget.shopOnly && page >= 4) && !authBusy && !gBusy && !shopBusy) goPage(page == 3 && signin ? 0 : page - 1); },
        child: Scaffold(
          backgroundColor: _bg,
          body: SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              reverseDuration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) {
                final a = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
                return FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: Offset(0, 0.028 * dir), end: Offset.zero).animate(a),
                    child: ScaleTransition(scale: Tween(begin: 0.988, end: 1.0).animate(a), child: child),
                  ),
                );
              },
              child: KeyedSubtree(
                key: ValueKey(page),
                child: [welcome(), problem(), howItWorks(), auth(), shop(), allSet()][page],
              ),
            ),
          ),
        ),
      );

  // Staggered fade/slide entrance: index i arrives after i-1.
  Widget st(int i, Widget child) {
    final begin = (0.08 * i).clamp(0.0, 0.6);
    final endd = (begin + 0.4).clamp(0.0, 1.0);
    final a = CurvedAnimation(parent: entrance, curve: Interval(begin, endd, curve: Curves.easeOutCubic));    return FadeTransition(
      opacity: a,
      child: SlideTransition(position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a), child: child),
    );
  }

  Widget pressable(VoidCallback? onTap, Widget child) {
    return _Press(onTap: onTap, child: child);
  }

  Widget cta(String label, VoidCallback? onTap, {bool busy = false}) => Opacity(opacity: onTap == null && !busy ? 0.55 : 1, child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
        child: pressable(busy ? null : onTap, Container(
          width: double.infinity, height: 58,
          decoration: BoxDecoration(color: _pink, borderRadius: BorderRadius.circular(16), boxShadow: const [
            BoxShadow(color: Color(0x33CC4F75), blurRadius: 18, offset: Offset(0, 8)),
          ]),
          child: Center(child: busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : Text(label, style: _ts(16, FontWeight.w700, Colors.white, ls: 0.1))),
        )),
      ));

  Widget dots(int at, int n) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < n; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 280), curve: Curves.easeOut,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == at ? 20 : 7, height: 7,
            decoration: BoxDecoration(color: i == at ? _pink : const Color(0xFFD8D8D8), borderRadius: BorderRadius.circular(4)),
          ),
      ]);

  Widget head(String t, [String? sub]) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Column(children: [
          Text(t, textAlign: TextAlign.center, style: _ts(27, FontWeight.w800, _ink, ls: -0.7, h: 1.18)),
          if (sub != null) Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(sub, textAlign: TextAlign.center, style: _ts(14.5, FontWeight.w500, _mut, h: 1.5)),
          ),
        ]),
      );

  Widget logo(double s) => ClipRRect(
        borderRadius: BorderRadius.circular(s * 0.24),
        child: Image.asset('assets/logo.jpg', width: s, height: s, fit: BoxFit.cover),
      );

  Widget livePill() => AnimatedBuilder(
        animation: pulse,
        builder: (_, _) {
          final v = Curves.easeInOut.transform(pulse.value);
          return Transform.scale(
            scale: 1 + 0.06 * v,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: _grn, borderRadius: BorderRadius.circular(20), boxShadow: [
                BoxShadow(color: _grn.withValues(alpha: 0.35 * (1 - v) + 0.1), blurRadius: 10 + 8 * v, spreadRadius: 1),
              ]),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 5, height: 5, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.6 + 0.4 * v), shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Text('LIVE', style: _ts(9.5, FontWeight.w800, Colors.white, ls: 1.2)),
              ]),
            ),
          );
        },
      );

  Widget previewCard(String name) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _line), boxShadow: const [
          BoxShadow(color: Color(0x14000000), blurRadius: 24, offset: Offset(0, 10)),
        ]),
        child: Column(children: [
          Row(children: [
            logo(42),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name.isEmpty ? 'Fairy Fashion' : name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: _ts(15, FontWeight.w800, _ink, ls: -0.2)),
              const SizedBox(height: 2),
              Text('shopmate.page/${(() { final x = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ''); return x.isEmpty ? 'fairyfashion' : x; })()}',
                  style: _ts(11.5, FontWeight.w600, _faint)),
            ])),
            livePill(),
          ]),
          const SizedBox(height: 14),
          Container(height: 1, color: _line),
          const SizedBox(height: 14),
          Row(children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(height: 64, decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF0F0EE), Color(0xFFE2E2DF)]),
                  borderRadius: BorderRadius.circular(12),
                ), child: Center(child: Icon(const [Icons.checkroom_outlined, Icons.dry_cleaning_outlined, Icons.shopping_bag_outlined][i], size: 24, color: const Color(0xFFB9B9B4)))),
                const SizedBox(height: 6),
                Text(const ['Cotton Kurta', 'Palazzo Pant', 'Silk Dupatta'][i], maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: _ts(10.5, FontWeight.w700, _ink, ls: -0.1)),
                Text(const ['Rs 899', 'Rs 749', 'Rs 499'][i], style: _ts(9.5, FontWeight.w700, _mut)),
              ])),
            ],
          ]),
        ]),
      );

  Widget bubble(String text, bool mine) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: const BoxConstraints(maxWidth: 280),
          decoration: BoxDecoration(
            color: mine ? _pink : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mine ? 16 : 4), bottomRight: Radius.circular(mine ? 4 : 16),
            ),
            border: mine ? null : Border.all(color: _line),
          ),
          child: Text(text, style: _ts(13.5, FontWeight.w600, mine ? Colors.white : _ink, h: 1.35)),
        ),
      );

  Widget field(String label, TextEditingController c,
          {TextInputType? kb, bool secret = false, String? hint, void Function(String)? onChanged, TextInputAction? action, VoidCallback? onSubmit, Iterable<String>? hints}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(left: 2, bottom: 7), child: Text(label, style: _ts(13, FontWeight.w700, _ink))),
          TextField(
            controller: c, keyboardType: kb, obscureText: secret && !showPw, onChanged: (v) { HapticFeedback.selectionClick(); onChanged?.call(v); },
            autocorrect: false, enableSuggestions: !secret,
            textInputAction: action, onSubmitted: (_) => onSubmit?.call(), autofillHints: hints,
            style: _ts(15, FontWeight.w600, _ink),
            decoration: InputDecoration(
              hintText: hint, hintStyle: _ts(14.5, FontWeight.w500, _faint),
              filled: true, fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _line)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _pink, width: 1.4)),
              suffixIcon: secret
                  ? IconButton(icon: Icon(showPw ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20, color: _faint),
                      onPressed: () => setState(() => showPw = !showPw))
                  : null,
            ),
          ),
        ]),
      );

  Widget errLine(String? e) => e == null
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.fromLTRB(22, 0, 22, 10), child: Text(e, style: _ts(13.5, FontWeight.w600, _red)));

  // ---- pages ----

  Widget welcome() => Column(children: [
        const Spacer(flex: 34),
        st(0, logo(92)),
        const SizedBox(height: 26),
        st(1, Text('S H O P M A T E', style: _ts(12, FontWeight.w800, _faint, ls: 2))),
        const SizedBox(height: 14),
        st(2, head('Your shop, live in minutes.', 'Your own online clothing store, without the cost or complexity of building a website.')),
        const Spacer(flex: 40),
        st(3, cta('Get started', () { signin = false; goPage(1); })),
        st(4, Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () { setState(() { signin = true; authErr = null; }); goPage(3); },
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 14), child: Text('I already have an account', style: _ts(14.5, FontWeight.w700, _ink))),
          ),
        )),
      ]);

  Widget problem() => Column(children: [
        const SizedBox(height: 14), dots(0, 3),
        const Spacer(flex: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Column(children: [
            st(0, const ChatPlay(items: [
              ('Hi, is this kurta available in M?', false),
              ('Price?', false),
              ('Can you send more photos?', false),
              ('Yes, all of it is on my shop link. Sizes, price, photos, everything.', true),
            ])),
          ]),
        ),
        const Spacer(flex: 16),
        st(4, head('Stop repeating yourself in chat.', 'Buyers ask the same things all day. Your shop answers before they ask.')),
        const Spacer(flex: 12),
        cta('Next', () => goPage(2)),
      ]);

  Widget howItWorks() => Column(children: [
        const SizedBox(height: 14), dots(1, 3),
        const Spacer(flex: 12),
        st(0, Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: previewCard('Fairy Fashion'))),
        const Spacer(flex: 14),
        st(1, head('One link does the selling.', 'Share it anywhere. Buyers browse, pick a size and order in a tap.')),
        const Spacer(flex: 12),
        cta('Next', () => goPage(3)),
      ]);

  Widget auth() => otpMode ? otpView() : ListView(padding: EdgeInsets.zero, keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
        const SizedBox(height: 14), dots(2, 3),
        const SizedBox(height: 60),
        st(0, head(signin ? 'Welcome back' : 'Create your account', signin ? 'Sign in to your shop.' : 'Set up your shop in a minute.')),
        const SizedBox(height: 26),
        st(1, field('Email', email, kb: TextInputType.emailAddress, action: TextInputAction.next, hints: const [AutofillHints.email])),
        st(2, field('Password', pw, secret: true, action: TextInputAction.done, onSubmit: authGo, hints: [signin ? AutofillHints.password : AutofillHints.newPassword])),
        errLine(authErr),
        const SizedBox(height: 6),
        cta(signin ? 'Sign in' : 'Continue', gBusy ? null : authGo, busy: authBusy),
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Center(child: Text('or', style: _ts(13, FontWeight.w600, _mut)))),
        googleBtn(),
        Center(child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: authBusy || gBusy ? null : () => setState(() { signin = !signin; authErr = null; }),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14), child: Text(signin ? 'New to Shopmate? Create an account' : 'Already have an account? Sign in',
              textAlign: TextAlign.center, style: _ts(13, FontWeight.w600, _mut))),
        )),
      ]);

  Widget shop() => ListView(padding: EdgeInsets.zero, keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
        const SizedBox(height: 14), dots(2, 3),
        const SizedBox(height: 22),
        st(0, Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: previewCard(shopName.text.trim()))),
        const SizedBox(height: 22),
        st(1, Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Name your shop', style: _ts(26, FontWeight.w800, _ink, ls: -0.7)),
          const SizedBox(height: 8),
          Text('This is what buyers see first. You can change it anytime.', style: _ts(14.5, FontWeight.w500, _mut, h: 1.5)),
        ]))),
        const SizedBox(height: 20),
        st(2, field('Shop name', shopName, onChanged: (_) => setState(() {}), action: TextInputAction.next)),
        st(3, Padding(padding: const EdgeInsets.fromLTRB(22, 0, 22, 14), child: PhoneField(controller: wa, country: waCountry, action: TextInputAction.done, onSubmit: shopGo))),
        errLine(shopErr),
        const SizedBox(height: 6),
        cta('Continue', shopGo, busy: shopBusy),
        if (widget.shopOnly) Center(child: GestureDetector(
          key: const Key('shop_signout'),
          behavior: HitTestBehavior.opaque,
          onTap: shopBusy ? null : () async {
            await widget.api.logout();
            if (!mounted) return;
            Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => OnboardingScreen(widget.api, startSignin: true)), (_) => false);
          },
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14), child: Text('Use a different account', style: _ts(13, FontWeight.w600, _mut))),
        )),
      ]);

  Widget allSet() => Column(children: [
        const Spacer(flex: 34),
        st(0, Container(
          width: 88, height: 88,
          decoration: const BoxDecoration(color: _pink, shape: BoxShape.circle, boxShadow: [
            BoxShadow(color: Color(0x33CC4F75), blurRadius: 24, offset: Offset(0, 10)),
          ]),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 40),
        )),
        const SizedBox(height: 30),
        st(1, head("You're all set!", 'Your shop link is ready. Add your first product and share it.')),
        const Spacer(flex: 40),
        st(2, cta('Go to home', done)),
      ]);
}

/// Chat mock that plays like a real conversation: typing dots, then each bubble in turn.
/// Replays every time it is built (each visit to the page).
class ChatPlay extends StatefulWidget {
  const ChatPlay({super.key, required this.items});
  final List<(String, bool)> items;
  @override
  State<ChatPlay> createState() => _ChatPlayState();
}

class _ChatPlayState extends State<ChatPlay> with SingleTickerProviderStateMixin {
  static const slotMs = 1250; // per message: typing window, then the bubble lands
  static const typeMs = 620;
  late final AnimationController c = AnimationController(
      vsync: this, duration: Duration(milliseconds: slotMs * widget.items.length + 500))
    ..forward();

  @override
  void dispose() { c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, _) {
          final ms = c.value * (slotMs * widget.items.length + 500);
          // Every bubble holds its final space from the first frame, so nothing around the chat moves.
          final kids = <Widget>[];
          for (var i = 0; i < widget.items.length; i++) {
            final local = ms - i * slotMs;
            final mine = widget.items[i].$2;
            final typing = local > 0 && local < typeMs;
            final ease = local <= typeMs ? 0.0 : Curves.easeOutCubic.transform(((local - typeMs) / 320).clamp(0.0, 1.0));
            kids.add(Stack(children: [
              Opacity(
                opacity: ease,
                child: Transform.translate(
                  offset: Offset(0, 8 * (1 - ease)),
                  child: _ChatBubble(text: widget.items[i].$1, mine: mine),
                ),
              ),
              if (typing) Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft, child: TypingDots(mine: mine)),
            ]));
          }
          return Column(children: kids);
        },
      );
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.text, required this.mine});
  final String text;
  final bool mine;
  @override
  Widget build(BuildContext context) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: const BoxConstraints(maxWidth: 280),
          decoration: BoxDecoration(
            color: mine ? _pink : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mine ? 16 : 4), bottomRight: Radius.circular(mine ? 4 : 16),
            ),
            border: mine ? null : Border.all(color: _line),
          ),
          child: Text(text, style: _ts(13.5, FontWeight.w600, mine ? Colors.white : _ink, h: 1.35)),
        ),
      );
}

/// Three dots bouncing like a typing indicator.
class TypingDots extends StatefulWidget {
  const TypingDots({super.key, this.mine = false});
  final bool mine;
  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: widget.mine ? _pink : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: widget.mine ? null : Border.all(color: _line),
        ),
        child: AnimatedBuilder(
          animation: c,
          builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Transform.translate(
                offset: Offset(0, -2.4 * (0.5 - (0.5 - ((c.value * 3 - i) % 1.0)).abs()) * 2),
                child: Container(
                  width: 6, height: 6,
                  decoration: BoxDecoration(
                    color: widget.mine ? Colors.white.withValues(alpha: 0.85) : _faint,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ]),
        ),
      );
}

/// Press feedback: gentle scale down while held.
class _Press extends StatefulWidget {
  const _Press({this.onTap, required this.child});
  final VoidCallback? onTap;
  final Widget child;
  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: widget.onTap,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => down = true),
        onTapUp: widget.onTap == null ? null : (_) => setState(() => down = false),
        onTapCancel: widget.onTap == null ? null : () => setState(() => down = false),
        child: AnimatedScale(
          scale: down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

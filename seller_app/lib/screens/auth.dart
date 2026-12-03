import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../api.dart';
import '../theme.dart';
import 'shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen(this.api, {super.key});
  final Api api;
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> {
  final em = TextEditingController(), pw = TextEditingController();
  late final server = TextEditingController(text: widget.api.baseUrl);
  bool busy = false, register = false, terms = false, showPw = false;
  String? err;

  Future<void> go() async {
    final email = em.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) return setState(() => err = 'Enter a valid email address.');
    if (pw.text.length < 10) return setState(() => err = 'Password needs at least 10 characters.');
    if (register && !terms) return setState(() => err = 'Please accept the Terms and Privacy Notice to create an account.');
    setState(() { busy = true; err = null; });
    widget.api.baseUrl = server.text.trim().replaceAll(RegExp(r'/+$'), '');
    try { await const FlutterSecureStorage().write(key: 'base', value: widget.api.baseUrl); } catch (_) {}
    try {
      register ? await widget.api.register(email, pw.text) : await widget.api.login(email, pw.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => AppShell(widget.api)));
    } catch (e) {
      if (mounted) setState(() { busy = false; err = friendly(e); });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(T.inset, T.s32, T.inset, T.s24), children: [
          Align(alignment: Alignment.centerLeft, child: Container(width: 48, height: 48, alignment: Alignment.center,
              decoration: BoxDecoration(color: T.primary, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 26))),
          const SizedBox(height: T.s24),
          const Text('Your store, managed simply.', style: T.title),
          const SizedBox(height: T.s8),
          Text(register ? 'Create your seller account to start your store.' : 'Sign in to manage products, stock and orders.', style: T.bodySmall),
          const SizedBox(height: T.s32),
          TextField(controller: em, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'Email')),
          const SizedBox(height: T.s12),
          TextField(controller: pw, obscureText: !showPw, autofillHints: [register ? AutofillHints.newPassword : AutofillHints.password],
              decoration: InputDecoration(labelText: 'Password', helperText: register ? 'At least 10 characters' : null,
                  suffixIcon: IconButton(tooltip: showPw ? 'Hide password' : 'Show password', onPressed: () => setState(() => showPw = !showPw),
                      icon: Icon(showPw ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: T.text2)))),
          if (register) Padding(padding: const EdgeInsets.only(top: T.s8), child: InkWell(
            onTap: () => setState(() => terms = !terms),
            child: Row(children: [
              Checkbox(value: terms, onChanged: (v) => setState(() => terms = v ?? false), activeColor: T.primary),
              const Expanded(child: Text('I agree to the Terms of Service and Privacy Notice.', style: T.bodySmall)),
            ]))),
          ValueListenableBuilder<String?>(valueListenable: widget.api.status, builder: (_, v, __) => v == null ? const SizedBox.shrink()
              : Padding(padding: const EdgeInsets.only(top: T.s12), child: Row(children: [
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: T.primary)),
                  const SizedBox(width: 8), Expanded(child: Text(v, style: T.bodySmall))]))),
          if (err != null) Padding(padding: const EdgeInsets.only(top: T.s12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline_rounded, size: 18, color: T.error), const SizedBox(width: 8),
            Expanded(child: Text(err!, style: T.bodySmall.copyWith(color: T.error)))])),
          const SizedBox(height: T.s24),
          FilledButton(onPressed: busy ? null : go, child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : Text(register ? 'Create account' : 'Sign in')),
          const SizedBox(height: T.s8),
          TextButton(onPressed: busy ? null : () => setState(() { register = !register; err = null; }),
              child: Text(register ? 'I already have an account' : 'New here? Create an account')),
          const SizedBox(height: T.s16),
          Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(
            tilePadding: EdgeInsets.zero, childrenPadding: EdgeInsets.zero,
            title: Text('Connection settings', style: T.bodySmall.copyWith(fontWeight: FontWeight.w500)),
            children: [TextField(controller: server, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Server address'))])),
        ])),
      );
}

import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shop_link/api.dart';
import 'package:shop_link/onboarding.dart';

void main() {
  final calls = <String>[];

  MockClient server() => MockClient((r) async {
        final p = r.url.path;
        calls.add('${r.method} $p');
        if (p == '/v1/auth/otp/send') {
          final taken = calls.where((c) => c == 'POST /v1/auth/register').isNotEmpty;
          if (taken) return http.Response(jsonEncode({'error': 'email_taken'}), 409, headers: {'content-type': 'application/json'});
          return http.Response(jsonEncode({'sent': true}), 200, headers: {'content-type': 'application/json'});
        }
        if (p == '/v1/auth/register') {
          final seen = calls.where((c) => c == 'POST /v1/auth/register').length > 1;
          if (seen) {
            return http.Response(jsonEncode({'error': 'email_taken'}), 409,
                headers: {'content-type': 'application/json'});
          }
          return http.Response(jsonEncode({'access_token': 'a', 'refresh_token': 'r'}), 200,
              headers: {'content-type': 'application/json'});
        }
        if (p == '/v1/auth/login') {
          return http.Response(jsonEncode({'access_token': 'a', 'refresh_token': 'r'}), 200,
              headers: {'content-type': 'application/json'});
        }
        if (p == '/v1/lite/stores') {
          return http.Response(jsonEncode({'id': 's1', 'slug': 'fairy-fashion-ab12'}), 201,
              headers: {'content-type': 'application/json'});
        }
        return http.Response('{}', 200, headers: {'content-type': 'application/json'});
      });

  Future<void> pumpOnboarding(WidgetTester t, Api api) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: OnboardingScreen(api)));
    await t.pump(const Duration(milliseconds: 100));
  }

  Future<void> advance(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200)); // entrance + page animations; pulse repeats forever, so no pumpAndSettle
    }
  }

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    final l = FontLoader('Manrope');
    for (final f in ['Regular', 'Bold']) {
      final file = File('assets/fonts/Manrope-$f.ttf');
      l.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await l.load();
    final inter = FontLoader('Inter');
    for (final f in ['Regular', 'Medium', 'SemiBold']) {
      inter.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Inter-$f.ttf').readAsBytesSync())));
    }
    await inter.load();
    final ic = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
    await ic.load();
  });
  setUp(calls.clear);

  testWidgets('sign-up flow: welcome to all set, real calls made', (t) async {
    final api = Api('https://x.test', client: server());
    await pumpOnboarding(t, api);
    await advance(t);
    expect(find.text('Your shop, live in minutes.'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/onb_1_welcome.png'));

    await t.tap(find.text('Get started'));
    await advance(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/onb_2_chat.png'));
    expect(find.text('Stop repeating yourself in chat.'), findsOneWidget);

    await t.tap(find.text('Next'));
    await advance(t);
    expect(find.text('One link does the selling.'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/onb_3_link.png'));

    await t.tap(find.text('Next'));
    await advance(t);
    expect(find.text('Create your account'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/onb_4_account.png'));

    // short password is rejected before any network call
    await t.enterText(find.byType(TextField).at(0), 'new@seller.com');
    await t.enterText(find.byType(TextField).at(1), 'short');
    await t.tap(find.text('Continue'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Password must be at least 10 characters.'), findsOneWidget);
    expect(calls.where((c) => c.contains('register')), isEmpty);

    await t.enterText(find.byType(TextField).at(1), 'a-long-enough-password');
    await t.tap(find.text('Continue'));
    await advance(t);
    expect(calls, contains('POST /v1/auth/otp/send'));
    expect(calls.where((c) => c.contains('register')), isEmpty);
    expect(find.text('Check your email'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/onb_5_otp.png'));
    expect(find.textContaining('Resend code in'), findsOneWidget);
    await t.enterText(find.byKey(const Key('otp_field')), '123');
    await t.tap(find.text('Verify'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Enter the 6-digit code from your email.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('otp_field')), '123456');
    await advance(t);
    expect(calls, contains('POST /v1/auth/register'));
    expect(find.text('Name your shop'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/onb_6_name.png'));

    // bad whatsapp number rejected
    await t.enterText(find.byType(TextField).at(0), 'Fairy Fashion');
    await t.enterText(find.byType(TextField).at(1), '123');
    await t.tap(find.text('Continue'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('India numbers have 10 digits.'), findsWidgets);

    await t.enterText(find.byType(TextField).at(1), '9876543210');
    await t.tap(find.text('Continue'));
    await advance(t);
    expect(calls, contains('POST /v1/lite/stores'));
    expect(find.text("You're all set!"), findsOneWidget);
    expect(find.text('Go to home'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/onb_7_allset.png'));
  });

  testWidgets('Android back steps one page at a time and never drops the account', (t) async {
    final api = Api('https://x.test', client: server());
    await pumpOnboarding(t, api);
    await advance(t);

    await t.tap(find.text('Get started'));
    await advance(t);
    expect(find.text('Stop repeating yourself in chat.'), findsOneWidget);

    // system back: page 1 -> welcome, app does not close
    await t.binding.handlePopRoute();
    await advance(t);
    expect(find.text('Your shop, live in minutes.'), findsOneWidget);

    await t.tap(find.text('Get started'));
    await advance(t);
    await t.tap(find.text('Next'));
    await advance(t);
    expect(find.text('One link does the selling.'), findsOneWidget);

    // page 2 -> page 1
    await t.binding.handlePopRoute();
    await advance(t);
    expect(find.text('Stop repeating yourself in chat.'), findsOneWidget);

    // forward to the auth page and register
    await t.tap(find.text('Next'));
    await advance(t);
    await t.tap(find.text('Next'));
    await advance(t);
    await t.enterText(find.byType(TextField).at(0), 'new@seller.com');
    await t.enterText(find.byType(TextField).at(1), 'a-long-enough-password');
    await t.tap(find.text('Continue'));
    await advance(t);
    // system back from the code step returns to the email form
    await t.binding.handlePopRoute();
    await advance(t);
    expect(find.text('Create your account'), findsOneWidget);
    await t.tap(find.text('Continue'));
    await advance(t);
    await t.enterText(find.byKey(const Key('otp_field')), '123456');
    await advance(t);
    expect(calls, contains('POST /v1/auth/register'));
    expect(find.text('Name your shop'), findsOneWidget);

    // back from Name-your-shop: returns to the auth page, account intact
    await t.binding.handlePopRoute();
    await advance(t);
    expect(find.text('Create your account'), findsOneWidget);
    expect(calls.where((c) => c.contains('register')).length, 1);
    expect(calls.where((c) => c.contains('logout')), isEmpty);

    // and forward again: register 409s, the login fallback signs the same account in
    await t.enterText(find.byType(TextField).at(1), 'a-long-enough-password');
    await t.tap(find.text('Continue'));
    await advance(t);
    expect(find.text('Name your shop'), findsOneWidget);
    expect(calls, contains('POST /v1/auth/login'));
  });

  testWidgets('sign-in path from welcome uses login', (t) async {
    final api = Api('https://x.test', client: server());
    await pumpOnboarding(t, api);
    await advance(t);
    await t.tap(find.text('I already have an account'));
    await advance(t);
    expect(find.text('Welcome back'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(0), 'old@seller.com');
    await t.enterText(find.byType(TextField).at(1), 'a-long-enough-password');
    await t.tap(find.text('Sign in'));
    await t.pump(const Duration(milliseconds: 500));
    expect(calls, contains('POST /v1/auth/login'));
    expect(calls.where((c) => c.contains('register')), isEmpty);
  });

  testWidgets('Back from sign-in goes to the first screen, not a middle page', (t) async {
    final api = Api('https://x.test', client: server());
    await pumpOnboarding(t, api);
    await advance(t);
    await t.tap(find.text('I already have an account'));
    await advance(t);
    expect(find.text('Welcome back'), findsOneWidget);
    await t.binding.handlePopRoute();
    await advance(t);
    expect(find.text('Your shop, live in minutes.'), findsOneWidget);
  });

  testWidgets('bad emails are rejected before any call; sign-in accepts shorter old passwords', (t) async {
    final api = Api('https://x.test', client: server());
    await pumpOnboarding(t, api);
    await advance(t);
    await t.tap(find.text('I already have an account'));
    await advance(t);
    for (final bad in ['a@b', 'no at sign.com', 'a@@b.com', 'a b@c.com']) {
      await t.enterText(find.byType(TextField).at(0), bad);
      await t.enterText(find.byType(TextField).at(1), 'whatever12345');
      await t.tap(find.text('Sign in'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('valid email'), findsOneWidget, reason: bad);
    }
    expect(calls.where((c) => c.contains('/auth/')), isEmpty);
    await t.enterText(find.byType(TextField).at(0), 'old@seller.com');
    await t.enterText(find.byType(TextField).at(1), 'short');
    await t.tap(find.text('Sign in'));
    await t.pump(const Duration(milliseconds: 500));
    expect(calls, contains('POST /v1/auth/login'));
  });

  testWidgets('sign-up asks for 10+ characters', (t) async {
    final api = Api('https://x.test', client: server());
    await pumpOnboarding(t, api);
    await advance(t);
    await t.tap(find.text('Get started'));
    await advance(t);
    await t.tap(find.text('Next'));
    await advance(t);
    await t.tap(find.text('Next'));
    await advance(t);
    await t.enterText(find.byType(TextField).at(0), 'new@seller.com');
    await t.enterText(find.byType(TextField).at(1), 'short12');
    await t.tap(find.text('Continue'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('at least 10'), findsOneWidget);
    expect(calls, isEmpty);
  });

  for (final cfg in const [[360.0, 1.0], [320.0, 1.6]]) {
    testWidgets('sweep: onboarding at ${cfg[0]}dp font ${cfg[1]}x, no overflow', (t) async {
      final api = Api('https://x.test', client: server());
      t.view.physicalSize = Size(cfg[0] * 2, 1600);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(key: const Key('shot'), child: MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (c, ch) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(cfg[1])), child: ch!),
        home: OnboardingScreen(api))));
      final bad = <String>[];
      var n = 0;
      Future<void> snap(String name) async {
        await advance(t);
        final ex = t.takeException();
        if (ex != null) bad.add('$name: $ex');
        await expectLater(find.byKey(const Key('shot')), matchesGoldenFile('goldens/sweep/ob_${cfg[0].toInt()}_${cfg[1]}_${n++}_$name.png'));
      }
      await snap('welcome');
      await t.tap(find.text('Get started')); await snap('problem');
      await t.tap(find.text('Next')); await snap('how');
      await t.tap(find.text('Next')); await snap('account');
      await t.enterText(find.byType(TextField).at(0), 'new@seller.com');
      await t.enterText(find.byType(TextField).at(1), 'a-long-enough-password');
      if (find.text('Continue').evaluate().isEmpty) { await t.drag(find.byType(ListView).last, const Offset(0, -700)); await t.pump(); } await t.ensureVisible(find.text('Continue')); await t.pump(); await t.tap(find.text('Continue')); await snap('otp');
      await t.enterText(find.byKey(const Key('otp_field')), '123456'); await snap('shop');
      await t.enterText(find.byType(TextField).at(0), 'Fairy Fashion');
      await t.enterText(find.byType(TextField).at(1), '123');
      if (find.text('Continue').evaluate().isEmpty) { await t.drag(find.byType(ListView).last, const Offset(0, -700)); await t.pump(); } await t.ensureVisible(find.text('Continue')); await t.pump(); await t.tap(find.text('Continue')); await snap('shop_err');
      await t.enterText(find.byType(TextField).at(1), '9876543210');
      if (find.text('Continue').evaluate().isEmpty) { await t.drag(find.byType(ListView).last, const Offset(0, -700)); await t.pump(); } await t.ensureVisible(find.text('Continue')); await t.pump(); await t.tap(find.text('Continue')); await snap('allset');
      expect(bad, isEmpty);
    });
  }
}

// DESIGN PREVIEW ONLY: renders seller screens with sample (Pexels, free licence) photos from /downloads/mock/ph.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/ui.dart';
import 'package:seller_app/theme.dart';
import 'package:seller_app/screens/shell.dart';
import 'package:seller_app/screens/coupons.dart';
import 'package:seller_app/screens/customers.dart';
import 'package:seller_app/screens/analytics.dart';
import 'package:seller_app/screens/team.dart';
import 'package:seller_app/screens/subscription.dart';
import 'package:seller_app/screens/create_store.dart';
import 'package:seller_app/screens/notifications.dart';
import 'package:seller_app/screens/settings_hub.dart';
import 'package:seller_app/screens/help.dart';
import 'package:seller_app/screens/inventory.dart';
import 'package:seller_app/screens/categories.dart';
import 'fakes.dart';

void main() {
  setUpAll(loadFonts);
  testWidgets('seller screens with sample photos', (t) async {
    final ids = ['19556879', '28512776', '14975739', '35445207'];
    var n = 0;
    fakeImage = () => 'sample:${ids[n++ % ids.length]}';
    photoProvider = (u) => FileImage(File('/downloads/mock/ph/p${u.split(':').last}.jpg'));
    t.view.physicalSize = const Size(412 * 2.5, 892 * 2.5);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    final api = fakeApi();
    final api2 = Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: AppShell(api)));
    Future<void> snap(String name) async {
      for (var i = 0; i < 8; i++) { await t.runAsync(() => Future.delayed(const Duration(milliseconds: 120))); await t.pump(const Duration(milliseconds: 100)); }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/preview_$name.png'));
    }
    await snap('home');
    await t.tap(find.text('Orders').last); await snap('orders');
    await t.tap(find.text('Products').last); await snap('products');
    await t.tap(find.text('More').last); await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Storefront')); await snap('branding');
    await t.tap(find.byTooltip('Back').last); await t.pump(const Duration(milliseconds: 400));
    await t.scrollUntilVisible(find.text('Returns and exchanges'), 120, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Returns and exchanges')); await snap('returns');
    await t.tap(find.textContaining('Exchange #2')); await snap('return_detail');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: CouponsScreen(api2)));
    await snap('coupons');
    await t.tap(find.text('New discount')); await snap('coupon_form');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: CustomersScreen(api2)));
    await snap('customers');
    await t.tap(find.text('Asha K')); await snap('customer_detail');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: AnalyticsScreen(api2)));
    await snap('analytics');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: TeamScreen(api2)));
    await snap('team');
    await t.tap(find.text('Invite')); await snap('team_invite');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: NotificationsScreen(api2)));
    await snap('notifications');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: SettingsHubScreen(api2)));
    await snap('settings_hub');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: HelpScreen(api2)));
    await snap('help');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: TicketScreen(api2, 't1')));
    await snap('ticket');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: InventoryScreen(api2)));
    await snap('inventory');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: LedgerScreen(api2)));
    await snap('ledger');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: CategoriesScreen(api2)));
    await snap('categories');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: CollectionsScreen(api2)));
    await snap('collections');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: CollectionScreen(api2, 'col1')));
    await snap('collection_detail');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: SubscriptionScreen(api2)));
    await snap('subscription');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: CreateStoreScreen(api, onDone: () {}, onLogout: () {})));
    await snap('wizard');
    await t.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(), home: CreateStoreScreen(api, onDone: () {}, onLogout: () {}, existing: {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'draft', 'wizard_progress': 7, 'business_category': 'fashion', 'operating_model': 'ready_stock', 'contact_phone': '9876543210', 'shipping_flat_paise': 6000, 'cod_fee_paise': 0, 'cod_enabled': true, 'policy_returns': '7-day returns on unworn items.', 'policy_shipping': ''})));
    await snap('wizard_checklist');

  });
}

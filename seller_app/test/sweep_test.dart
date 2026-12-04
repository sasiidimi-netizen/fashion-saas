import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seller_app/screens/shell.dart';
import 'package:seller_app/screens/abandoned.dart';
import 'package:seller_app/screens/analytics.dart';
import 'package:seller_app/screens/branding.dart';
import 'package:seller_app/screens/categories.dart';
import 'package:seller_app/screens/coupons.dart';
import 'package:seller_app/screens/customers.dart';
import 'package:seller_app/screens/drafts.dart';
import 'package:seller_app/screens/help.dart';
import 'package:seller_app/screens/inventory.dart';
import 'package:seller_app/screens/menus.dart';
import 'package:seller_app/screens/more.dart';
import 'package:seller_app/screens/notifications.dart';
import 'package:seller_app/screens/orders.dart';
import 'package:seller_app/screens/pages.dart';
import 'package:seller_app/screens/products.dart';
import 'package:seller_app/screens/returns.dart';
import 'package:seller_app/screens/reviews.dart';
import 'package:seller_app/screens/settings_hub.dart';
import 'package:seller_app/screens/subscription.dart';
import 'package:seller_app/screens/team.dart';
import 'package:seller_app/screens/theme_editor.dart';
import 'package:seller_app/theme.dart';
import 'fakes.dart';

// Layout sweep: every ctx-only screen at 320px and at 360px with 1.6x text,
// fails on any RenderFlex overflow or build exception.
Ctx ctxFor(api) => Ctx(api, {'id': 's1', 'name': 'Mundakkal Threads', 'slug': 'mundakkal', 'status': 'published', 'role': 'owner'}, () async {}, (i, {ordersFilter}) {}, () async {});

void main() {
  setUpAll(loadFonts);
  final screens = <String, Widget Function(Ctx)>{
    'abandoned': (c) => AbandonedScreen(c), 'analytics': (c) => AnalyticsScreen(c), 'branding': (c) => BrandingScreen(c),
    'categories': (c) => CategoriesScreen(c), 'coupons': (c) => CouponsScreen(c), 'customers': (c) => CustomersScreen(c),
    'drafts': (c) => DraftsScreen(c), 'help': (c) => HelpScreen(c), 'inventory': (c) => InventoryScreen(c), 'menus': (c) => MenusScreen(c),
    'notifications': (c) => NotificationsScreen(c), 'pages': (c) => PagesScreen(c), 'returns': (c) => ReturnsScreen(c), 'reviews': (c) => ReviewsScreen(c),
    'settingsHub': (c) => SettingsHubScreen(c), 'settings': (c) => SettingsScreen(c), 'subscription': (c) => SubscriptionScreen(c), 'team': (c) => TeamScreen(c),
    'homeSections': (c) => HomeSectionsScreen(c), 'order': (c) => OrderScreen(c, 'o1042'), 'product': (c) => ProductScreen(c, 'p1'), 'newProduct': (c) => NewProductScreen(c),
  };
  for (final cfg in const [[320.0, 1.0], [360.0, 1.6]]) {
    for (final e in screens.entries) {
      testWidgets('${e.key} @${cfg[0].toInt()} x${cfg[1]}', (t) async {
        t.view.physicalSize = Size(cfg[0] * 2, 800 * 2);
        t.view.devicePixelRatio = 2.0;
        addTearDown(t.view.reset);
        final api = fakeApi();
        await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(),
            builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(cfg[1])), child: w!), home: e.value(ctxFor(api))));
        for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 100)); }
        expect(t.takeException(), isNull);
      });
    }
  }
}

// Smoke test for the auction / profile / logins / agent screens against a running backend.
// Read-only: the auction form is filled in to check the live calculation but never saved.
//
//   flutter drive --driver test_driver/integration_test.dart \
//     --target integration_test/features_test.dart -d <simulator> \
//     --dart-define=USER=admin --dart-define=PASS=admin123 --dart-define=API_URL=http://localhost:8000/api \
//     --dart-define=AGENT_USER=<agent> --dart-define=AGENT_PASS=<password>   (agent part is optional)

import 'package:chit_fund_mobile/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _user = String.fromEnvironment('USER', defaultValue: 'admin');
const _pass = String.fromEnvironment('PASS', defaultValue: 'admin123');
const _agentUser = String.fromEnvironment('AGENT_USER');
const _agentPass = String.fromEnvironment('AGENT_PASS');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int ms = 900]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(WidgetTester t, Finder f, {int seconds = 20}) async {
    for (var i = 0; i < seconds * 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty) return;
    }
    throw TestFailure('Timed out waiting for $f');
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t, 700);
    await binding.takeScreenshot(name);
  }

  Future<void> tab(WidgetTester t, String label) async {
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
    await settle(t, 300);
  }

  Future<void> login(WidgetTester t, String u, String p) async {
    await waitFor(t, find.text('Login'));
    await t.enterText(find.widgetWithText(TextField, 'Username'), u);
    await t.enterText(find.widgetWithText(TextField, 'Password'), p);
    await t.tap(find.text('Login'));
  }

  testWidgets('new feature screens', (t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString('chit_theme', 'light');
    app.main();
    await login(t, _user, _pass);
    await waitFor(t, find.text('Chit Value by Group'));
    await shot(t, 'f00-dashboard');
    await t.tap(find.text('My Balance').first);
    await waitFor(t, find.text('Current balance'));
    await shot(t, 'f00b-my-balance');
    await t.pageBack();
    await settle(t);

    // ---- group → auction tab, fill the form to see the calculation
    await tab(t, 'Groups');
    await waitFor(t, find.textContaining('/month'));
    await t.tap(find.text('1 LAKH GROUP A').first);
    await waitFor(t, find.text('Current month'));
    await t.tap(find.text('Auction'));
    await waitFor(t, find.text('Record auction'));
    await t.enterText(find.widgetWithText(TextField, 'Auction amount (₹)'), '85000');
    await settle(t);
    await t.drag(find.byType(ListView).first, const Offset(0, -250));
    await shot(t, 'f01-auction-form');
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await shot(t, 'f02-auction-history');
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await shot(t, 'f02b-auction-cards');
    await t.drag(find.byType(ListView).first, const Offset(0, 2000));
    await settle(t);
    await t.tap(find.text('Ledger'));
    await settle(t);
    await shot(t, 'f03-ledger');
    await t.drag(find.byType(ListView).first, const Offset(0, -500));
    await shot(t, 'f03b-ledger-month');
    await t.pageBack();
    await settle(t);

    // ---- customer profile
    await tab(t, 'Members');
    await waitFor(t, find.textContaining(' members'));
    await t.tap(find.textContaining('arun').first);
    await waitFor(t, find.text('CUSTOMER ID'));
    await shot(t, 'f04-profile');
    await t.drag(find.byType(ListView).first, const Offset(0, -700));
    await shot(t, 'f05-profile-tickets');
    await t.drag(find.byType(ListView).first, const Offset(0, -800));
    await shot(t, 'f05b-profile-months');
    await t.pageBack();
    await settle(t);

    // ---- logins
    await t.tap(find.byTooltip('Logins'));
    await waitFor(t, find.text('Logins'));
    await settle(t, 1200);
    await shot(t, 'f06-logins');
    await t.tap(find.byTooltip('New login'));
    await waitFor(t, find.text('Agent — customer dues only'));
    await shot(t, 'f07-new-login');
    await t.tapAt(const Offset(200, 80)); // close the sheet
    await settle(t);
    await t.pageBack();
    await settle(t);

    // ---- agent view
    if (_agentUser.isNotEmpty) {
      await t.tap(find.byTooltip('Logout'));
      await settle(t, 400);
      await t.tap(find.text('Logout').last);
      await login(t, _agentUser, _agentPass);
      await waitFor(t, find.text('Customer Dues'));
      await settle(t, 1500);
      await shot(t, 'f08-agent');
      expect(find.byType(NavigationBar), findsNothing);
    }
  });
}

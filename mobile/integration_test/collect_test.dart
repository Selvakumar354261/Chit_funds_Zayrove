// Saves a real payment, so run it ONLY against a test backend, e.g.:
//
//   flutter drive --driver test_driver/integration_test.dart \
//     --target integration_test/collect_test.dart -d <simulator> \
//     --dart-define=SERVER=http://localhost:8011/api --dart-define=AMOUNT=3000
//
// Expects a test DB with one active group whose first ticket has a balance.

import 'package:chit_fund_mobile/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _server = String.fromEnvironment('SERVER');
const _amount = String.fromEnvironment('AMOUNT', defaultValue: '3000');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(WidgetTester t, Finder f, {int seconds = 20}) async {
    for (var i = 0; i < seconds * 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty) return;
    }
    throw TestFailure('Timed out waiting for $f');
  }

  Future<void> settle(WidgetTester t, [int ms = 900]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t, 700);
    await binding.takeScreenshot(name);
  }

  testWidgets('collect any amount with Auto', (t) async {
    if (_server.isEmpty) fail('Pass --dart-define=SERVER=<test backend>/api (this test writes data)');
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString('chit_server', _server);
    await prefs.setString('chit_theme', 'light');
    app.main();
    await waitFor(t, find.text('Login'));
    await t.enterText(find.widgetWithText(TextField, 'Username'), 'admin');
    await t.enterText(find.widgetWithText(TextField, 'Password'), 'admin123');
    await t.tap(find.text('Login'));
    await waitFor(t, find.text('Chit Value by Group'));

    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Groups')));
    await waitFor(t, find.textContaining('/month'));
    await t.tap(find.textContaining('/month').first);
    await waitFor(t, find.text('Current month'));
    await shot(t, 'c1-group-before');

    await t.tap(find.text('Collect').first);
    await waitFor(t, find.text('Auto — oldest unpaid month first'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Amount (₹)'), _amount);
    await settle(t);
    await waitFor(t, find.text('Will be applied to:'));
    await shot(t, 'c2-auto-preview');

    await t.ensureVisible(find.text('Save payment'));
    await t.tap(find.text('Save payment'));
    await waitFor(t, find.textContaining('Saved '));
    await shot(t, 'c3-saved');

    await t.tap(find.text('Receipt'));
    await waitFor(t, find.text('PAYMENT RECEIPT'));
    await shot(t, 'c4-receipt');
    await t.tap(find.byType(BackButton));
    await settle(t);
    // close the sheet and look at the group's members tab
    await t.tapAt(const Offset(200, 40)); // above the sheet
    await settle(t, 1500);
    await shot(t, 'c5-group-after');
  });
}

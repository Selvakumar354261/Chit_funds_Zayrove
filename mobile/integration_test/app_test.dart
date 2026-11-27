// Smoke test against a running backend: logs in, walks every tab and the main
// detail screens, and screenshots each. Read-only — it never creates or deletes data.
//
//   flutter drive --driver test_driver/integration_test.dart \
//     --target integration_test/app_test.dart -d <simulator> \
//     --dart-define=USER=admin --dart-define=PASS=admin123 --dart-define=API_URL=http://localhost:8000/api

import 'package:chit_fund_mobile/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _user = String.fromEnvironment('USER', defaultValue: 'admin');
const _pass = String.fromEnvironment('PASS', defaultValue: 'admin123');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// Pump frames until [f] shows up (network calls are real, so pumpAndSettle can't be used).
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

  Future<void> tab(WidgetTester t, String label) async {
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
    await settle(t, 300);
  }

  testWidgets('walk every screen', (t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString('chit_theme', 'dark');
    app.main();
    await waitFor(t, find.text('Login'));
    await shot(t, '01-login-dark');

    await t.enterText(find.widgetWithText(TextField, 'Username'), _user);
    await t.enterText(find.widgetWithText(TextField, 'Password'), _pass);
    await t.tap(find.text('Login'));
    await waitFor(t, find.text('Chit Value by Group'));
    await shot(t, '02-dashboard-dark');

    await t.drag(find.byType(ListView).first, const Offset(0, -700));
    await shot(t, '03-dashboard-dark-scrolled');

    await tab(t, 'Groups');
    await waitFor(t, find.textContaining(' groups'));
    await shot(t, '04-groups');

    // open the first group card
    await waitFor(t, find.textContaining('/month'));
    await t.tap(find.textContaining('/month').first);
    await waitFor(t, find.text('Current month'));
    await shot(t, '05-group-members');

    await t.tap(find.text('Ledger'));
    await settle(t);
    await shot(t, '06-group-ledger');

    if (find.text('Add').evaluate().isNotEmpty) {
      await t.tap(find.text('Add'));
      await waitFor(t, find.text('Register new member'));
      await shot(t, '07-group-add-members');
    }
    await t.pageBack();
    await settle(t);

    await tab(t, 'Members');
    await waitFor(t, find.textContaining(' members'));
    await shot(t, '08-members');

    await t.tap(find.textContaining(' ticket').first); // member row subtitle
    await waitFor(t, find.text('Customer ID'.toUpperCase()));
    await shot(t, '09-member-detail');
    await t.pageBack();
    await settle(t);

    await tab(t, 'Payments');
    await waitFor(t, find.text('Save payment'));
    await shot(t, '10-payments');

    await tab(t, 'Reports');
    await waitFor(t, find.text('Total pending'));
    await shot(t, '11-reports-dues');

    await t.tap(find.text('Collections'));
    await waitFor(t, find.text('Total collected'));
    await shot(t, '12-reports-collections');

    // switch to light mode via the top icon and look at the dashboard again
    await tab(t, 'Dashboard');
    await waitFor(t, find.text('Chit Value by Group'));
    await t.tap(find.byTooltip('Switch to light mode'));
    await settle(t);
    await shot(t, '13-dashboard-light');

    await tab(t, 'Members');
    await waitFor(t, find.textContaining(' members'));
    await t.tap(find.byTooltip('Edit').first);
    await waitFor(t, find.text('Document type'));
    await shot(t, '14-member-edit-light');
    await t.tap(find.byIcon(Icons.close));
    await settle(t);

    // ---- Tamil: switch with the அ button, then walk the tabs again
    await t.tap(find.byTooltip('Switch to Tamil'));
    await settle(t);
    await waitFor(t, find.text('உறுப்பினர்கள்'));
    await shot(t, '15-members-tamil');

    await tab(t, 'முகப்பு');
    await waitFor(t, find.text('குழு வாரியான சீட்டுத் தொகை'));
    await shot(t, '16-dashboard-tamil');

    await tab(t, 'குழுக்கள்');
    await waitFor(t, find.textContaining('/மாதம்'));
    await t.tap(find.textContaining('/மாதம்').first);
    await waitFor(t, find.text('நடப்பு மாதம்'));
    await shot(t, '17-group-tamil');
    await t.tap(find.text('கணக்கேடு'));
    await settle(t);
    await shot(t, '18-ledger-tamil');
    await t.tap(find.byType(BackButton)); // pageBack() looks for the English "Back" tooltip
    await settle(t);
    await settle(t);

    await tab(t, 'வசூல்');
    await waitFor(t, find.text('வசூலைச் சேமி'));
    await shot(t, '19-payments-tamil');

    await tab(t, 'அறிக்கைகள்');
    await waitFor(t, find.text('மொத்த நிலுவை'));
    await shot(t, '20-reports-tamil');

    // back to English for the next run
    await t.tap(find.byTooltip('ஆங்கிலத்திற்கு மாற்று'));
    await settle(t);
    await waitFor(t, find.text('Reports'));
  });
}

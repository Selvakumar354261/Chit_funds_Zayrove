// Checks the app talks to the live server: no server field on the login screen,
// and a wrong password is answered by the live backend. Creates nothing.
//   flutter drive --driver test_driver/integration_test.dart --target integration_test/live_login_test.dart -d <simulator>
import 'package:chit_fund_mobile/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('login screen uses the live server', (t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString('chit_server', 'http://localhost:8000/api'); // an old saved address must be ignored
    app.main();
    for (var i = 0; i < 100 && find.text('Login').evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('Server'), findsNothing);
    await t.enterText(find.widgetWithText(TextField, 'Username'), 'no-such-user');
    await t.enterText(find.widgetWithText(TextField, 'Password'), 'wrong-pass');
    await t.tap(find.text('Login'));
    for (var i = 0; i < 200 && find.text('Invalid username or password').evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await binding.takeScreenshot('live-login');
    expect(find.text('Invalid username or password'), findsOneWidget);
  });
}

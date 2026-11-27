import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens/agent_home.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'format.dart';
import 'i18n.dart';
import 'session.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([initializeDateFormatting('en_IN'), initializeDateFormatting('ta')]);
  await Future.wait([session.load(), themeController.load(), langController.load()]);
  runApp(const ChitApp());
}

final navigatorKey = GlobalKey<NavigatorState>();

class ChitApp extends StatelessWidget {
  const ChitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeController,
      builder: (_, mode, _) => ListenableBuilder(
        listenable: Listenable.merge([session, langController]),
        builder: (_, _) => MaterialApp(
          navigatorKey: navigatorKey,
          title: productName,
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          // date picker, dialogs etc. follow the in-app language switch
          locale: isTamil ? const Locale('ta', 'IN') : const Locale('en', 'IN'),
          supportedLocales: const [Locale('en', 'IN'), Locale('en', 'US'), Locale('ta', 'IN')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // logging out (or a 401) swaps the whole stack back to the login screen
          home: !session.isAuthed
              ? const LoginScreen()
              : session.isAgent
                  ? const AgentHome()
                  : const HomeShell(),
        ),
      ),
    );
  }
}

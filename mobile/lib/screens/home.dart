import 'package:flutter/material.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'dashboard.dart';
import 'logins.dart';
import 'groups.dart';
import 'members.dart';
import 'payments.dart';
import 'reports.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;

  static const _tabs = [
    ('Overview', 'Dashboard', Icons.space_dashboard_outlined),
    ('Chit Groups', 'Groups', Icons.groups_2_outlined),
    ('Members', 'Members', Icons.person_outline),
    ('Payments', 'Payments', Icons.payments_outlined),
    ('Reports', 'Reports', Icons.bar_chart_outlined),
  ];

  Widget _page(int i) => switch (i) {
        0 => const DashboardScreen(),
        1 => const GroupsScreen(),
        2 => const MembersScreen(),
        3 => const PaymentsScreen(),
        _ => const ReportsScreen(),
      };

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AppBackground(
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 12,
          title: Row(children: [
            Image.asset('assets/logo.png', height: 36),
            const SizedBox(width: 10),
            Expanded(child: Text(tr(_tabs[_i].$1), overflow: TextOverflow.ellipsis)),
          ]),
          actions: [
            IconButton(
              tooltip: tr('Logins'),
              icon: const Icon(Icons.manage_accounts_outlined),
              onPressed: () => go(context, const LoginsScreen()),
            ),
            const TopActions(),
          ],
        ),
        body: Column(children: [
          const PlanBanner(),
          Expanded(child: KeyedSubtree(key: ValueKey(_i), child: _page(_i))),
        ]),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          child: NavigationBar(
            selectedIndex: _i,
            height: 66,
            onDestinationSelected: (i) => setState(() => _i = i),
            destinations: [
              for (final (_, label, icon) in _tabs) NavigationDestination(icon: Icon(icon), label: tr(label)),
            ],
          ),
        ),
      ),
    );
  }
}

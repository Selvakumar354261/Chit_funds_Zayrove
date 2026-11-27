import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// The only screen an agent sees: how much each customer has to pay.
class AgentHome extends StatefulWidget {
  const AgentHome({super.key});

  @override
  State<AgentHome> createState() => _AgentHomeState();
}

class _AgentHomeState extends State<AgentHome> {
  final _body = GlobalKey<AsyncBodyState<(List<AgentDue>, double)>>();
  final _search = TextEditingController();
  bool _onlyDue = true;

  Future<(List<AgentDue>, double)> _load() async {
    final d = await api.get('/agent/dues', {'q': _search.text.trim()});
    final total = d['total_due'];
    return (listOf(d['items'], AgentDue.fromJson), total is num ? total.toDouble() : double.tryParse('$total') ?? 0.0);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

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
            Expanded(child: Text(tr('Customer Dues'), overflow: TextOverflow.ellipsis)),
          ]),
          actions: const [TopActions()],
        ),
        body: Column(children: [
          const PlanBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: tr('Search name, phone or group'),
                prefixIcon: const Icon(Icons.search),
              ),
              onSubmitted: (_) => _body.currentState?.reload(),
              onChanged: (_) => _body.currentState?.reload(),
            ),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            title: Text(tr('Only customers with dues')),
            value: _onlyDue,
            onChanged: (v) => setState(() => _onlyDue = v),
          ),
          Expanded(
            child: AsyncBody<(List<AgentDue>, double)>(
              key: _body,
              load: _load,
              builder: (context, data, reload) {
                final (items, total) = data;
                final shown = _onlyDue ? items.where((i) => i.due > 0).toList() : items;
                return PageList(children: [
                  StatGrid(children: [
                    StatTile(label: tr('Total to collect'), value: money(total), tone: Tone.warn),
                    StatTile(label: tr('Customers with dues'), value: '${items.where((i) => i.due > 0).length}'),
                  ]),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    child: shown.isEmpty
                        ? EmptyBox(tr('No dues'))
                        : Rows(children: [
                            for (final i in shown)
                              InfoRow(
                                onTap: () => callPhone(i.memberPhone),
                                title: nm(i.memberName, i.memberNameTa, i.memberReferredBy),
                                subtitle: '${i.memberPhone}\n${i.groupName} · #${i.ticketNo}'
                                    '${i.currentMonthBalance > 0 ? ' · ${tr('This month')}: ${money(i.currentMonthBalance)}' : ''}',
                                trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                  Text(i.due > 0 ? money(i.due) : tr('Nil'),
                                      style: TextStyle(color: i.due > 0 ? p.danger : p.ok, fontWeight: FontWeight.w700)),
                                  Icon(Icons.call_outlined, size: 18, color: p.brand),
                                ]),
                              ),
                          ]),
                  ),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../pdf.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'dashboard.dart';
import 'group_detail.dart';
import 'member_detail.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _tab = 'dues';
  List<Group> _groups = [];
  int? _groupId;
  String _from = monthStart();
  String _to = today();
  DuesReport? _dues;
  CollectionsReport? _coll;
  final _body = GlobalKey<AsyncBodyState<Object>>();

  @override
  void initState() {
    super.initState();
    api.get('/groups').then((d) {
      if (mounted) setState(() => _groups = listOf(d, Group.fromJson));
    }).catchError((_) {});
  }

  String get _groupLabel => _groupId == null ? tr('All groups') : _groups.firstWhere((g) => g.id == _groupId).name;

  Future<Object> _load() async {
    if (_tab == 'dues') {
      return _dues = DuesReport.fromJson(await api.get('/reports/dues', {'group_id': _groupId}));
    }
    return _coll = CollectionsReport.fromJson(
        await api.get('/reports/collections', {'from_date': _from, 'to_date': _to, 'group_id': _groupId}));
  }

  void _reload() => _body.currentState?.reload();

  void _print() {
    if (_tab == 'dues' && _dues != null) printDues(_dues!, _groupLabel);
    if (_tab == 'collections' && _coll != null) printCollections(_coll!, _from, _to, _groupLabel);
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        // top space so the floating "Group" label isn't clipped under the app bar
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(children: [
          Expanded(
            child: DropdownButtonFormField<int?>(
              initialValue: _groupId,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr('Group')),
              items: [
                DropdownMenuItem(value: null, child: Text(tr('All groups'))),
                for (final g in _groups) DropdownMenuItem(value: g.id, child: Text(g.name)),
              ],
              onChanged: (v) {
                setState(() => _groupId = v);
                _reload();
              },
            ),
          ),
          const SizedBox(width: 8),
          IconButton.outlined(onPressed: _print, tooltip: tr('Print'), icon: const Icon(Icons.print_outlined)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'dues', label: Text(tr('Pending dues'))),
              ButtonSegment(value: 'collections', label: Text(tr('Collections'))),
            ],
            selected: {_tab},
            showSelectedIcon: false,
            onSelectionChanged: (s) {
              setState(() => _tab = s.first);
              _reload();
            },
          ),
        ),
      ),
      Expanded(
        child: AsyncBody<Object>(
          key: _body,
          load: _load,
          builder: (context, data, reload) =>
              data is DuesReport ? _DuesView(data) : _collectionsView(data as CollectionsReport),
        ),
      ),
    ]);
  }

  Widget _collectionsView(CollectionsReport r) {
    final p = context.pal;
    return PageList(children: [
      Row(children: [
        Expanded(child: DateField(label: tr('From'), value: _from, onChanged: (v) {
          setState(() => _from = v);
          _reload();
        })),
        const SizedBox(width: 10),
        Expanded(child: DateField(label: tr('To'), value: _to, onChanged: (v) {
          setState(() => _to = v);
          _reload();
        })),
      ]),
      const SizedBox(height: 12),
      StatGrid(children: [
        StatTile(label: tr('Total collected'), value: money(r.total), tone: Tone.good),
        StatTile(label: tr('Receipts'), value: '${r.count}'),
        for (final e in r.byMode.entries) StatTile(label: modeName(e.key), value: money(e.value)),
      ]),
      _amountTable(tr('Day-wise'), {for (final e in r.byDay.entries) fmtDate(e.key): e.value}, r.count == 0),
      _amountTable(tr('Group-wise'), r.byGroup, r.count == 0),
      SectionTitle(tr('All receipts')),
      GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: r.payments.isEmpty
            ? EmptyBox(tr('No collections'))
            : Column(children: [
                Rows(children: [for (final pay in r.payments) PaymentRow(pay)]),
                Divider(height: 1, color: p.line),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(children: [
                    Expanded(child: Text(tr('Total'), style: TextStyle(fontWeight: FontWeight.w700))),
                    Text(money(r.total), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                ),
              ]),
      ),
    ]);
  }

  Widget _amountTable(String title, Map<String, double> rows, bool empty) {
    final p = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(title),
      GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: empty
            ? Padding(padding: const EdgeInsets.all(12), child: Text(tr('No collections'), style: TextStyle(color: p.muted)))
            : Rows(children: [
                for (final e in rows.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(children: [
                      Expanded(child: Text(e.key)),
                      Text(money(e.value), style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                  ),
              ]),
      ),
    ]);
  }
}

class _DuesView extends StatelessWidget {
  final DuesReport r;
  const _DuesView(this.r);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageList(children: [
      StatGrid(children: [
        StatTile(label: tr('Total pending'), value: money(r.totalDue), tone: Tone.warn),
        StatTile(label: tr('Tickets with dues'), value: '${r.items.length}'),
      ]),
      GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: r.items.isEmpty
            ? EmptyBox(tr('No pending dues 🎉'))
            : Rows(children: [
                for (final e in r.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          InkWell(
                            onTap: () => go(context, MemberDetailScreen(memberId: e.memberId)),
                            child: Text(nm(e.memberName, e.memberNameTa, e.memberReferredBy), style: TextStyle(fontWeight: FontWeight.w700, color: p.accentInk)),
                          ),
                          const SizedBox(height: 2),
                          InkWell(
                            onTap: () => go(context, GroupDetailScreen(groupId: e.groupId)),
                            child: Text(tr('{a} #{b} · {c}/month', {'a': e.groupName, 'b': e.ticketNo, 'c': money(e.monthlyAmount)}),
                                style: TextStyle(color: p.ink2, fontSize: 12.5)),
                          ),
                          Text(
                            tr('Paid {a} of {b} · {c} months due', {'a': money(e.totalPaid), 'b': money(e.expected), 'c': (e.due / e.monthlyAmount).toStringAsFixed(1)}),
                            style: TextStyle(color: p.muted, fontSize: 12),
                          ),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(money(e.due), style: TextStyle(color: p.danger, fontWeight: FontWeight.w700)),
                        TextButton.icon(
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () => callPhone(e.memberPhone),
                          icon: const Icon(Icons.call_outlined, size: 16),
                          label: Text(e.memberPhone, style: const TextStyle(fontSize: 12)),
                        ),
                      ]),
                    ]),
                  ),
              ]),
      ),
    ]);
  }
}

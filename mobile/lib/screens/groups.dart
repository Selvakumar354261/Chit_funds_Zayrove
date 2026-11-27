import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/member_picker.dart';
import 'group_detail.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  String _filter = 'active';
  final _body = GlobalKey<AsyncBodyState<List<Group>>>();

  Future<List<Group>> _load() async => listOf(await api.get('/groups', {'status': _filter}), Group.fromJson);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        heroTag: 'newGroup',
        tooltip: tr('New group'),
        onPressed: () async {
          await go(context, const NewGroupScreen());
          _body.currentState?.reload();
        },
        child: const Icon(Icons.add, size: 28),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'active', label: Text(tr('Active'))),
              ButtonSegment(value: 'closed', label: Text(tr('Closed'))),
              ButtonSegment(value: '', label: Text(tr('All'))),
            ],
            selected: {_filter},
            showSelectedIcon: false,
            onSelectionChanged: (s) {
              setState(() => _filter = s.first);
              _body.currentState?.reload();
            },
          ),
        ),
        Expanded(
          child: AsyncBody<List<Group>>(
            key: _body,
            load: _load,
            builder: (context, groups, reload) => PageList(children: [
              Text(tr('{n} groups', {'n': groups.length}), style: TextStyle(color: p.muted)),
              const SizedBox(height: 10),
              if (groups.isEmpty) GlassCard(child: EmptyBox(tr('No groups. Create your first chit group.'))),
              for (final g in groups)
                GlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  onTap: () async {
                    await go(context, GroupDetailScreen(groupId: g.id));
                    reload();
                  },
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text(g.name,
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.accentInk)),
                      ),
                      Pill.status(context, g.status),
                    ]),
                    const SizedBox(height: 4),
                    Text('${money(g.chitValue)} · ${tr('{a}/month · from {b}', {'a': money(g.monthlyAmount), 'b': fmtDate(g.startDate)})}',
                        style: TextStyle(color: p.muted, fontSize: 12.5)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: KV(tr('Month'), Text('${g.currentMonth} / ${g.durationMonths}'))),
                      Expanded(child: KV(tr('Tickets'), Text('${g.enrolledCount} / ${g.durationMonths}'))),
                      Expanded(child: KV(tr('Collected'), Text(money(g.totalCollected)))),
                      Expanded(
                        child: KV(tr('Pending'),
                            Text(g.totalDue > 0 ? money(g.totalDue) : '—', style: TextStyle(color: p.danger))),
                      ),
                    ]),
                  ]),
                ),
              const SizedBox(height: 70),
            ]),
          ),
        ),
      ]),
    );
  }
}

class NewGroupScreen extends StatefulWidget {
  const NewGroupScreen({super.key});

  @override
  State<NewGroupScreen> createState() => _NewGroupScreenState();
}

class _NewGroupScreenState extends State<NewGroupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _value = TextEditingController(text: '100000');
  final _months = TextEditingController(text: '20');
  final _commissionPct = TextEditingController();
  String _start = today();
  final List<Member> _members = [];
  String? _error;
  bool _busy = false;

  int get _maxMembers => int.tryParse(_months.text) ?? 0;
  double get _autoMonthly {
    final v = double.tryParse(_value.text) ?? 0;
    return v > 0 && _maxMembers > 0 ? v / _maxMembers : 0;
  }

  Future<bool> _addMember(Member m) async {
    if (_members.length >= _maxMembers) {
      setState(() => _error = tr('Group has only {n} tickets', {'n': _maxMembers}));
      return false;
    }
    setState(() {
      _error = null;
      _members.add(m);
    });
    return true;
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_members.length > _maxMembers) {
      return setState(() =>
          _error = tr('Group has only {n} tickets, remove {m} member(s)', {'n': _maxMembers, 'm': _members.length - _maxMembers}));
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    int groupId;
    try {
      final g = await api.post('/groups', {
        'name': _name.text.trim(),
        'chit_value': double.parse(_value.text),
        'duration_months': int.parse(_months.text),
        'commission_pct': double.tryParse(_commissionPct.text.trim()) ?? 0,
        'start_date': _start,
      });
      groupId = g['id'];
    } catch (e) {
      setState(() {
        _error = e.toString();
        _busy = false;
      });
      return;
    }
    // ticket numbers follow list order; a failure on one member doesn't stop the rest
    final failed = <String>[];
    for (final (i, m) in _members.indexed) {
      try {
        await api.post('/groups/$groupId/members', {'member_id': m.id, 'ticket_no': i + 1, 'joined_on': _start});
      } catch (e) {
        failed.add('${nm(m.name, m.nameTa, m.referredBy)}: $e');
      }
    }
    if (!mounted) return;
    if (failed.isNotEmpty) {
      await showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(tr('Group created')),
          content: Text('${tr('Some members were not added:')}\n\n${failed.join('\n')}'),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('OK')))],
        ),
      );
    }
    if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => GroupDetailScreen(groupId: groupId)));
  }

  String _commissionHelper() {
    final pct = double.tryParse(_commissionPct.text.trim()) ?? 0;
    final value = double.tryParse(_value.text.trim()) ?? 0;
    if (pct <= 0 || value <= 0) return tr('For every auction in this group');
    final c = value * pct / 100;
    return tr('= {a} · bidding starts at {b}', {'a': money(c), 'b': money(value - c)});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SubPage(
      title: tr('New chit group'),
      body: Form(
        key: _form,
        child: PageList(children: [
          if (_error != null) Banner2(_error!),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: tr('Group name'), hintText: tr('e.g. 1L-20M-Nov26')),
                validator: (v) => v!.trim().isEmpty ? tr('Required') : null,
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: _value,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: tr('Chit value (₹)')),
                    onChanged: (_) => setState(() {}),
                    validator: (v) => (double.tryParse(v!) ?? 0) > 0 ? null : tr('Enter amount'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _months,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: tr('Months'), helperText: tr('= no. of members')),
                    onChanged: (_) => setState(() {}),
                    validator: (v) {
                      final n = int.tryParse(v!) ?? 0;
                      return n >= 1 && n <= 120 ? null : tr('1 to 120');
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: tr('Installment (until auction)'),
                  helperText: tr('Chit value ÷ months'),
                ),
                child: Text(_autoMonthly > 0 ? '${money(_autoMonthly)}/${tr('month')}' : '—',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _commissionPct,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: tr('Commission (%)'),
                  hintText: tr('e.g. 10'),
                  helperText: _commissionHelper(),
                ),
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  final n = double.tryParse(v!.trim()) ?? 0;
                  return v.trim().isNotEmpty && (double.tryParse(v.trim()) == null || n < 0 || n >= 100) ? tr('0 to 99') : null;
                },
              ),
              const SizedBox(height: 12),
              DateField(label: tr('Start date'), value: _start, onChanged: (v) => setState(() => _start = v)),
            ]),
          ),
          SectionTitle(tr('Members'),
              trailing: Text(tr('{a} / {b} · optional', {'a': _members.length, 'b': _maxMembers}),
                  style: TextStyle(color: p.muted, fontSize: 12.5))),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, m) in _members.indexed)
                InfoRow(
                  leading: Text('#${i + 1}', style: TextStyle(color: p.brand, fontWeight: FontWeight.w700)),
                  title: nm(m.name, m.nameTa, m.referredBy),
                  subtitle: '${m.memberCode ?? ''} · ${m.phone}',
                  trailing: IconButton(
                    icon: Icon(Icons.remove_circle_outline, color: p.danger),
                    onPressed: () => setState(() => _members.removeAt(i)),
                  ),
                ),
              if (_members.isNotEmpty) const SizedBox(height: 10),
              if (_members.length < _maxMembers)
                MemberPicker(
                  onPick: _addMember,
                  markIds: [for (final m in _members) m.id],
                  buttonLabel: tr('+ Add as ticket #{n}', {'n': _members.length + 1}),
                ),
            ]),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy
                ? tr('Creating…')
                : _members.isNotEmpty
                    ? tr('Create group with {n} member(s)', {'n': _members.length})
                    : tr('Create group')),
          ),
        ]),
      ),
    );
  }
}

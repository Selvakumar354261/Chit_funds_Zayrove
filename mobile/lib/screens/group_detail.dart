import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../pdf.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/member_picker.dart';
import '../widgets/payment_form.dart';
import 'member_detail.dart';

class GroupDetailScreen extends StatefulWidget {
  final int groupId;
  const GroupDetailScreen({super.key, required this.groupId});

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  Ledger? _ledger;
  List<Enrollment> _tickets = [];
  String? _error;
  String _tab = 'members';

  int get gid => widget.groupId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([api.get('/reports/groups/$gid/ledger'), api.get('/groups/$gid/members')]);
      if (!mounted) return;
      setState(() {
        _ledger = Ledger.fromJson(r[0]);
        _tickets = listOf(r[1], Enrollment.fromJson);
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _toggleStatus(Group g) async {
    final status = g.isActive ? 'closed' : 'active';
    if (!await confirmDialog(context, tr('Mark this group as {s}?', {'s': tr(status)}))) return;
    try {
      await api.put('/groups/$gid', {'status': status});
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _editGroup(Group g) async {
    final name = TextEditingController(text: g.name);
    final pct = TextEditingController(text: plainNum(g.commissionPct));
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Edit group')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: InputDecoration(labelText: tr('Group name'))),
          const SizedBox(height: 12),
          TextField(
            controller: pct,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: tr('Commission (%)'),
              helperText: tr('Saved auctions keep their commission'),
            ),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Save'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api.put('/groups/$gid', {'name': name.text.trim(), 'commission_pct': double.tryParse(pct.text.trim()) ?? 0});
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _delete() async {
    if (!await confirmDialog(context, tr('Delete this group permanently?'), confirmText: tr('Delete'), danger: true)) return;
    try {
      await api.delete('/groups/$gid');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _removeTicket(Enrollment t) async {
    if (!await confirmDialog(context, tr('Remove {name} (ticket #{n}) from this group?', {'name': nm(t.memberName, t.memberNameTa, t.memberReferredBy), 'n': t.ticketNo}),
        confirmText: tr('Remove'), danger: true)) {
      return;
    }
    try {
      await api.delete('/groups/$gid/members/${t.id}');
      _load();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  void _collect(Enrollment t) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('Collect — #{n} {name}', {'n': t.ticketNo, 'name': nm(t.memberName, t.memberNameTa, t.memberReferredBy)}),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            PaymentForm(groupId: gid, enrollmentId: t.id, onSaved: (_) => _load()),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = _ledger;
    if (l == null) {
      return SubPage(
        title: tr('Group'),
        body: Center(
          child: _error != null
              ? Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center))
              : const CircularProgressIndicator(),
        ),
      );
    }
    final g = l.group;
    final p = context.pal;
    return SubPage(
      title: g.name,
      actions: [
        PopupMenuButton<String>(
          onSelected: (v) {
            if (v == 'edit') _editGroup(g);
            if (v == 'status') _toggleStatus(g);
            if (v == 'delete') _delete();
            if (v == 'print') printLedger(l);
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'edit', child: Text(tr('Edit group'))),
            PopupMenuItem(value: 'status', child: Text(g.isActive ? tr('Close group') : tr('Reopen'))),
            PopupMenuItem(value: 'print', child: Text(tr('Print ledger'))),
            PopupMenuItem(value: 'delete', child: Text(tr('Delete'), style: TextStyle(color: p.danger))),
          ],
        ),
      ],
      body: RefreshIndicator(
        onRefresh: _load,
        child: PageList(children: [
          Row(children: [
            Pill.status(context, g.status),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                tr('{a} · {b} months · {c}/month · {p}% commission · started {d}',
                    {'a': money(g.chitValue), 'b': g.durationMonths, 'c': money(g.monthlyAmount), 'p': plainNum(g.commissionPct), 'd': fmtDate(g.startDate)}),
                style: TextStyle(color: p.muted, fontSize: 12.5),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          if (_error != null) Banner2(_error!),
          StatGrid(children: [
            StatTile(label: tr('Current month'), value: '${g.currentMonth} / ${g.durationMonths}'),
            StatTile(label: tr('Tickets filled'), value: '${g.enrolledCount} / ${g.durationMonths}'),
            StatTile(label: tr('Collected'), value: money(g.totalCollected), tone: Tone.good),
            StatTile(label: tr('Pending'), value: money(g.totalDue), tone: Tone.warn),
          ]),
          const SizedBox(height: 4),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'members', label: Text(tr('Members ({n})', {'n': _tickets.length}))),
              if (g.isActive) ButtonSegment(value: 'add', label: Text(tr('Add'))),
              ButtonSegment(value: 'auctions', label: Text(tr('Auction'))),
              ButtonSegment(value: 'ledger', label: Text(tr('Ledger'))),
            ],
            selected: {_tab == 'add' && !g.isActive ? 'members' : _tab},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
          const SizedBox(height: 14),
          if (_tab == 'members' || (_tab == 'add' && !g.isActive)) _membersTab(g),
          if (_tab == 'add' && g.isActive)
            _AddMembersTab(group: g, tickets: _tickets, onChange: _load, onRemove: _removeTicket),
          if (_tab == 'auctions') _AuctionsTab(group: g, tickets: _tickets, onChange: _load),
          if (_tab == 'ledger') _LedgerTab(l),
        ]),
      ),
    );
  }

  Widget _membersTab(Group g) {
    final p = context.pal;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: _tickets.isEmpty
          ? Column(children: [
              EmptyBox(tr('No members yet.')),
              if (g.isActive)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: TextButton(onPressed: () => setState(() => _tab = 'add'), child: Text(tr('Add members'))),
                ),
            ])
          : Rows(children: [
              for (final t in _tickets)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    InkWell(
                      onTap: () => go(context, MemberDetailScreen(memberId: t.memberId)).then((_) => _load()),
                      child: Row(children: [
                        Text('#${t.ticketNo}', style: TextStyle(color: p.brand, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(nm(t.memberName, t.memberNameTa, t.memberReferredBy), style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(tr('{phone} · joined {date}', {'phone': t.memberPhone, 'date': fmtDate(t.joinedOn)}),
                                style: TextStyle(color: p.muted, fontSize: 12)),
                            if (t.auctionMonth != null)
                              Text(tr('Chit taken: M{m} · {a}', {'m': t.auctionMonth, 'a': money(t.auctionAmount)}),
                                  style: TextStyle(color: p.ok, fontSize: 12, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                        t.due > 0
                            ? Text(money(t.due), style: TextStyle(color: p.danger, fontWeight: FontWeight.w700))
                            : Text(tr('Nil'), style: TextStyle(color: p.ok, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    const SizedBox(height: 8),
                    MonthProgress(month: t.monthsElapsed, paid: t.currentMonthPaid, balance: t.currentMonthBalance),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(
                        child: Text(t.advance > 0
                            ? tr('Paid {a} · advance {b}', {'a': money(t.totalPaid), 'b': money(t.advance)})
                            : tr('Paid {a} of {b}', {'a': money(t.totalPaid), 'b': money(t.expected)}),
                            style: TextStyle(color: p.ink2, fontSize: 12.5)),
                      ),
                      if (g.isActive)
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 14)),
                          onPressed: () => _collect(t),
                          child: Text(tr('Collect')),
                        ),
                      if (t.totalPaid == 0) ...[
                        const SizedBox(width: 6),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 34),
                            foregroundColor: p.danger,
                            side: BorderSide(color: p.danger.withValues(alpha: .4)),
                          ),
                          onPressed: () => _removeTicket(t),
                          child: Text(tr('Remove')),
                        ),
                      ],
                    ]),
                  ]),
                ),
            ]),
    );
  }
}

class _AddMembersTab extends StatefulWidget {
  final Group group;
  final List<Enrollment> tickets;
  final Future<void> Function() onChange;
  final void Function(Enrollment) onRemove;
  const _AddMembersTab({required this.group, required this.tickets, required this.onChange, required this.onRemove});

  @override
  State<_AddMembersTab> createState() => _AddMembersTabState();
}

class _AddMembersTabState extends State<_AddMembersTab> {
  int? _ticket;
  String _joinedOn = today();
  String? _error;
  String? _success;
  bool _busy = false;

  Map<int, Enrollment> get _taken => {for (final t in widget.tickets) t.ticketNo: t};
  List<int> get _free => [for (var s = 1; s <= widget.group.durationMonths; s++) if (!_taken.containsKey(s)) s];

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final free = _free;
    // keep the selected ticket on an open slot as slots fill up
    if (_ticket == null || _taken.containsKey(_ticket)) _ticket = free.isEmpty ? null : free.first;
    final g = widget.group;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('Tickets'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          Text(tr('{a} open of {b} · tap an open ticket to pick it', {'a': free.length, 'b': g.durationMonths}),
              style: TextStyle(color: p.muted, fontSize: 12.5)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.25,
            children: [
              for (var s = 1; s <= g.durationMonths; s++) _slot(s),
            ],
          ),
        ]),
      ),
      const SizedBox(height: 12),
      GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('Add member'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          if (free.isEmpty)
            Banner2(tr('All {n} tickets are filled.', {'n': g.durationMonths}), ok: true)
          else ...[
            if (_error != null) Banner2(_error!),
            if (_success != null) Banner2(_success!, ok: true),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  isExpanded: true, // long Tamil labels must not overflow
                  key: ValueKey('ticket$_ticket'),
                  initialValue: _ticket,
                  decoration: InputDecoration(labelText: tr('Ticket no')),
                  items: [for (final t in free) DropdownMenuItem(value: t, child: Text('#$t'))],
                  onChanged: (v) => setState(() => _ticket = v),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: DateField(label: tr('Joined on'), value: _joinedOn, onChanged: (v) => setState(() => _joinedOn = v))),
            ]),
            const SizedBox(height: 12),
            MemberPicker(
              onPick: _add,
              busy: _busy,
              markIds: [for (final t in widget.tickets) t.memberId],
              buttonLabel: tr('+ Add as ticket #{n}', {'n': _ticket}),
            ),
          ],
        ]),
      ),
    ]);
  }

  Widget _slot(int s) {
    final p = context.pal;
    final t = _taken[s];
    if (t != null) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.brandSoft.withValues(alpha: .5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.line),
        ),
        child: Stack(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('#$s', style: TextStyle(color: p.brand, fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 2),
            Text(nm(t.memberName, t.memberNameTa, t.memberReferredBy), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(t.memberPhone, maxLines: 1, style: TextStyle(color: p.muted, fontSize: 11)),
          ]),
          if (t.totalPaid == 0)
            Positioned(
              top: -6,
              right: -6,
              child: IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: tr('Remove from group'),
                icon: Icon(Icons.close, size: 16, color: p.danger),
                onPressed: () => widget.onRemove(t),
              ),
            ),
        ]),
      );
    }
    final on = _ticket == s;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _ticket = s),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: on ? p.brandSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? p.brand : p.line.withValues(alpha: p.line.a * 2), width: on ? 1.6 : 1.2),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('#$s', style: TextStyle(color: p.brand, fontWeight: FontWeight.w700, fontSize: 12)),
          const Spacer(),
          Text(tr('Open'), style: TextStyle(color: on ? p.accentInk : p.muted, fontSize: 12)),
        ]),
      ),
    );
  }

  Future<bool> _add(Member m) async {
    final ticket = _ticket;
    if (ticket == null) return false;
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      await api.post('/groups/${widget.group.id}/members', {'member_id': m.id, 'ticket_no': ticket, 'joined_on': _joinedOn});
      setState(() => _success = tr('{name} added as ticket #{n}', {'name': nm(m.name, m.nameTa, m.referredBy), 'n': ticket}));
      await widget.onChange();
      return true;
    } catch (e) {
      setState(() => _error = e.toString());
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

/// Ticket × month grid. Scrolls sideways; first column stays visible.
/// Ledger: one month at a time (easy), or every month in one grid.
class _LedgerTab extends StatefulWidget {
  final Ledger l;
  const _LedgerTab(this.l);

  @override
  State<_LedgerTab> createState() => _LedgerTabState();
}

class _LedgerTabState extends State<_LedgerTab> {
  bool _grid = false;
  late int _sel = widget.l.currentMonth < 1 ? 1 : widget.l.currentMonth;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SegmentedButton<bool>(
        segments: [
          ButtonSegment(value: false, label: Text(tr('Month view'))),
          ButtonSegment(value: true, label: Text(tr('All months'))),
        ],
        selected: {_grid},
        showSelectedIcon: false,
        onSelectionChanged: (v) => setState(() => _grid = v.first),
      ),
      const SizedBox(height: 12),
      if (_grid) _LedgerGrid(widget.l) else _monthView(context),
    ]);
  }

  Widget _monthView(BuildContext context) {
    final p = context.pal;
    final l = widget.l;
    final g = l.group;
    final cur = l.currentMonth;
    final amt = g.monthAmount(_sel);
    final future = _sel > cur;
    final winner = l.rows.where((r) => r.auctionMonth == _sel).firstOrNull;
    final expected = amt * l.rows.length;
    final collected = l.monthTotals['$_sel'] ?? 0;
    Color stateColor(int m) {
      final a = g.monthAmount(m);
      if (m > cur) return l.rows.any((r) => (r.months['$m'] ?? 0) > 0) ? p.brand : p.line;
      return l.rows.any((r) => (r.months['$m'] ?? 0) < a) ? p.danger : p.ok;
    }

    final pending = future ? <LedgerRow>[] : l.rows.where((r) => (r.months['$_sel'] ?? 0) < amt).toList();
    final pendingAmt = pending.fold<double>(0, (s, r) => s + (amt - (r.months['$_sel'] ?? 0)));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 52,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final m in l.months)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                onTap: () => setState(() => _sel = m),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 84,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: m == _sel ? p.brandSoft : p.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: m == _sel ? p.brand : p.line),
                  ),
                  child: Row(children: [
                    // state colour strip: green all paid, red pending, blue advance, grey not started
                    Container(width: 4, color: stateColor(m)),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(7, 6, 4, 6),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                          // "M1" + a small NOW tag; shrinks to fit instead of cutting the word
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Text('M$m', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: m == cur ? p.accentInk : null)),
                              if (m == cur) ...[
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(color: p.brand, borderRadius: BorderRadius.circular(4)),
                                  child: Text(tr('NOW'), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                                ),
                              ],
                            ]),
                          ),
                          Text(monthLabel(g.startDate, m), style: TextStyle(color: p.muted, fontSize: 10.5)),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('Month {m} · {d}', {'m': _sel, 'd': monthLabel(g.startDate, _sel)}), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(tr('Each member pays {a}', {'a': money(amt)}), style: TextStyle(color: p.ink2)),
          Text(
            winner != null
                ? tr('Chit taken by {n} for {a}', {'n': nm(winner.memberName, winner.memberNameTa), 'a': money(winner.auctionAmount)})
                : (future ? tr('Auction not done yet') : tr('No auction recorded for this month')),
            style: TextStyle(color: winner != null ? p.ink2 : p.muted),
          ),
          const SizedBox(height: 12),
          Text.rich(TextSpan(children: [
            TextSpan(text: money(collected), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            TextSpan(text: ' ${tr('collected of {a}', {'a': money(expected)})}', style: TextStyle(color: p.ink2)),
          ])),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: expected > 0 ? (collected / expected).clamp(0, 1) : 0, minHeight: 7, backgroundColor: p.line, color: p.ok),
          ),
          const SizedBox(height: 6),
          Text(
            future
                ? tr('Month not started')
                : pending.isEmpty
                    ? tr('Everyone has paid')
                    : tr('{n} still to pay {a}', {'n': pending.length, 'a': money(pendingAmt)}),
            style: TextStyle(color: p.muted, fontSize: 12.5),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: Rows(children: [
          for (final r in l.rows)
            Builder(builder: (context) {
              final paid = r.months['$_sel'] ?? 0;
              final bal = (amt - paid) > 0 ? amt - paid : 0.0;
              final (String, Color) st = future
                  ? (paid > 0 ? tr('Paid in advance') : tr('Not started'), paid > 0 ? p.brand : p.muted)
                  : paid >= amt
                      ? (paid > amt ? tr('Paid · {a} extra', {'a': money(paid - amt)}) : tr('Paid'), p.ok)
                      : paid > 0
                          ? (tr('Part paid'), p.warn)
                          : (tr('Not paid'), p.danger);
              return InfoRow(
                title: '#${r.ticketNo} ${nm(r.memberName, r.memberNameTa, r.memberReferredBy)}${r.auctionMonth == _sel ? '  · ${tr('TOOK CHIT')}' : ''}',
                subtitle: tr('Paid {a}', {'a': money(paid)}) + (bal > 0 ? ' · ${future ? tr('{a} later', {'a': money(bal)}) : tr('bal {a}', {'a': money(bal)})}' : ''),
                trailing: Pill(st.$1, color: st.$2, bg: st.$2.withValues(alpha: .1)),
              );
            }),
        ]),
      ),
    ]);
  }
}

/// Ticket × month grid (all months at once).
class _LedgerGrid extends StatelessWidget {
  final Ledger l;
  const _LedgerGrid(this.l);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final g = l.group;
    const rowH = 44.0, headH = 58.0, nameW = 130.0, cellW = 74.0;

    Widget cell(String text,
            {Color? fg, Color? bg, bool bold = false, double w = cellW, double h = rowH, TextAlign align = TextAlign.right}) =>
        Container(
          width: w,
          height: h,
          alignment: align == TextAlign.right ? Alignment.centerRight : Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: bg, border: Border(bottom: BorderSide(color: p.line))),
          child: Text(text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: align,
              style: TextStyle(color: fg, fontSize: 12.5, fontWeight: bold ? FontWeight.w700 : FontWeight.w500)),
        );

    (String, Color?, Color?) status(LedgerRow r, int m) {
      final paid = r.months['$m'] ?? 0;
      final future = m > l.currentMonth;
      if (paid >= g.monthAmount(m)) return (plainNum(paid), p.ok, p.okSoft);
      if (paid > 0) return (plainNum(paid), p.warn, p.warnSoft);
      if (future) return ('·', p.muted, null);
      return ('0', p.danger, p.dangerSoft);
    }

    final header = TextStyle(color: p.ink2, fontSize: 11, fontWeight: FontWeight.w700);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Pill(tr('paid'), color: p.ok, bg: p.okSoft),
        Pill(tr('partial'), color: p.warn, bg: p.warnSoft),
        Pill(tr('due'), color: p.danger, bg: p.dangerSoft),
        const SizedBox(width: 4),
        TextButton.icon(onPressed: () => printLedger(l), icon: const Icon(Icons.print_outlined, size: 18), label: Text(tr('Print ledger'))),
      ]),
      const SizedBox(height: 10),
      GlassCard(
        padding: EdgeInsets.zero,
        child: l.rows.isEmpty
            ? EmptyBox(tr('No members yet.'))
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // fixed first column
                Column(children: [
                  Container(width: nameW, height: headH, alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
                      child: Text(tr('TICKET / MEMBER'), style: header)),
                  for (final r in l.rows) cell('#${r.ticketNo} ${nm(r.memberName, r.memberNameTa, r.memberReferredBy)}', w: nameW, align: TextAlign.left, bold: true),
                  cell(tr('Total'), w: nameW, align: TextAlign.left, bold: true),
                ]),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Column(children: [
                      Row(children: [
                        for (final m in l.months)
                          Container(
                            width: cellW,
                            height: headH,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Text('M$m', style: header),
                              Text(monthLabel(g.startDate, m), style: TextStyle(color: p.muted, fontSize: 10)),
                              Text(plainNum(g.monthAmount(m)),
                                  style: TextStyle(color: g.monthAmount(m) != g.monthlyAmount ? p.ok : p.muted, fontSize: 10)),
                            ]),
                          ),
                        cell(tr('PAID'), fg: p.ink2, w: 96, h: headH, bold: true),
                        cell(tr('DUE'), fg: p.ink2, w: 96, h: headH, bold: true),
                      ]),
                      for (final r in l.rows)
                        Row(children: [
                          for (final m in l.months)
                            Builder(builder: (_) {
                              final (t, fg, bg) = status(r, m);
                              return cell(t, fg: fg, bg: bg);
                            }),
                          cell(money(r.totalPaid), w: 96),
                          cell(r.due > 0 ? money(r.due) : '—', fg: p.danger, w: 96),
                        ]),
                      Row(children: [
                        for (final m in l.months)
                          cell((l.monthTotals['$m'] ?? 0) > 0 ? plainNum(l.monthTotals['$m']!) : '', bold: true),
                        cell(money(g.totalCollected), w: 96, bold: true),
                        cell(money(g.totalDue), w: 96, bold: true),
                      ]),
                    ]),
                  ),
                ),
              ]),
      ),
    ]);
  }
}


/// Monthly auction (ஏலம்): who took the chit each month and for how much.
class _AuctionsTab extends StatefulWidget {
  final Group group;
  final List<Enrollment> tickets;
  final Future<void> Function() onChange;
  const _AuctionsTab({required this.group, required this.tickets, required this.onChange});

  @override
  State<_AuctionsTab> createState() => _AuctionsTabState();
}

class _AuctionsTabState extends State<_AuctionsTab> {
  List<Auction>? _auctions;
  int? _month;
  int? _enrollmentId;
  String _date = today();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  // what the chosen ticket already paid per month (its own share is only the unpaid balance)
  Map<int, double> _paidByMonth = {};

  Future<void> _pickTicket(int? id) async {
    setState(() {
      _enrollmentId = id;
      _paidByMonth = {};
    });
    if (id == null) return;
    try {
      final list = listOf(await api.get('/payments', {'enrollment_id': id}), Payment.fromJson);
      final m = <int, double>{};
      for (final p in list) {
        m[p.monthNo] = (m[p.monthNo] ?? 0) + p.amount;
      }
      if (mounted && _enrollmentId == id) setState(() => _paidByMonth = m);
    } catch (_) {}
  }
  String? _error;
  bool _busy = false;

  Group get g => widget.group;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = listOf(await api.get('/groups/${g.id}/auctions'), Auction.fromJson);
      if (mounted) setState(() => _auctions = list);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  List<int> get _openMonths {
    final done = {for (final a in _auctions ?? <Auction>[]) a.monthNo};
    return [for (var m = 1; m <= g.durationMonths; m++) if (!done.contains(m)) m];
  }

  List<Enrollment> get _openTickets => widget.tickets.where((t) => t.auctionId == null).toList();

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    final month = _month ?? (_openMonths.isEmpty ? null : _openMonths.first);
    if (month == null || _enrollmentId == null || amount <= 0) {
      setState(() => _error = tr('Select month, ticket and amount'));
      return;
    }
    if (amount > g.chitValue - g.commissionAmount) {
      setState(() => _error = tr('Auction amount cannot be more than {a}', {'a': money(g.chitValue - g.commissionAmount)}));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.post('/groups/${g.id}/auctions', {
        'enrollment_id': _enrollmentId,
        'month_no': month,
        'amount': amount,
        'auction_date': _date,
        'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      });
      _amount.clear();
      _note.clear();
      _enrollmentId = null;
      _month = null;
      await _load();
      await widget.onChange();
      if (mounted) toast(context, tr('Auction saved'));
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Auction a) async {
    if (!await confirmDialog(context, tr('Delete month {m} auction?', {'m': a.monthNo}), confirmText: tr('Delete'), danger: true)) return;
    try {
      await api.delete('/groups/${g.id}/auctions/${a.id}');
      await _load();
      await widget.onChange();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final auctions = _auctions;
    if (auctions == null) {
      return _error != null ? Banner2(_error!) : const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    final openMonths = _openMonths;
    final openTickets = _openTickets;
    final month = openMonths.contains(_month) ? _month : (openMonths.isEmpty ? null : openMonths.first);
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    // commission is fixed per group (% of chit value); the bid can go up to chit value − commission
    final commission = g.commissionAmount;
    final maxBid = g.chitValue - commission;
    final total = amount + commission;
    // every ticket pays this for the auction month; the winner's share comes out of the payout
    final installment = amount > 0 ? (total / g.durationMonths * 100).roundToDouble() / 100 : 0.0;
    final paidBefore = month == null ? 0.0 : (_paidByMonth[month] ?? 0);
    final ownCut = (installment - paidBefore) > 0 ? installment - paidBefore : 0.0;
    final payout = amount - ownCut;

    Widget calcRow(String label, double v, {bool strong = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(color: strong ? p.ink : p.ink2, fontSize: 13))),
            Text(money(v), style: TextStyle(fontWeight: strong ? FontWeight.w700 : FontWeight.w600, color: color)),
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_error != null) Banner2(_error!),
      if (g.isActive)
        GlassCard(
          margin: const EdgeInsets.only(bottom: 12),
          child: openMonths.isEmpty || openTickets.isEmpty
              ? Text(openMonths.isEmpty ? tr('All months are auctioned.') : tr('Every ticket has already taken the chit.'),
                  style: TextStyle(color: p.ok, fontWeight: FontWeight.w600))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(tr('Record auction'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: month,
                        decoration: InputDecoration(labelText: tr('Month')),
                        items: [
                          for (final m in openMonths)
                            DropdownMenuItem(value: m, child: Text('M$m · ${monthLabel(g.startDate, m)}', overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) => setState(() => _month = v),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: DateField(label: tr('Auction date'), value: _date, onChanged: (v) => setState(() => _date = v))),
                  ]),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: openTickets.any((t) => t.id == _enrollmentId) ? _enrollmentId : null,
                    decoration: InputDecoration(labelText: tr('Taken by')),
                    items: [
                      for (final t in openTickets)
                        DropdownMenuItem(
                          value: t.id,
                          child: Text('#${t.ticketNo} — ${nm(t.memberName, t.memberNameTa, t.memberReferredBy)}', overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: _pickTicket,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: tr('Auction amount (₹)'),
                      helperText: tr('Bidding starts at {a}', {'a': money(maxBid)}),
                      errorText: amount > maxBid ? tr('Auction amount cannot be more than {a}', {'a': money(maxBid)}) : null,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  if (amount > 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.line),
                      ),
                      child: Column(children: [
                        calcRow(tr('Auction amount'), amount),
                        calcRow(tr('+ Commission ({p}%)', {'p': plainNum(g.commissionPct)}), commission),
                        calcRow(tr('Total'), total, strong: true),
                        Divider(color: p.line, height: 12),
                        calcRow(tr('Each ticket pays this month (÷ {n})', {'n': g.durationMonths}), installment,
                            strong: true, color: p.ok),
                        calcRow(
                            paidBefore > 0
                                ? tr("− Winner's own share ({a} − {b} paid)", {'a': money(installment), 'b': money(paidBefore)})
                                : tr('− Winner\'s own share'),
                            ownCut),
                        calcRow(tr('Pay to winner'), payout, strong: true),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(controller: _note, decoration: InputDecoration(labelText: tr('Note (optional)'))),
                  const SizedBox(height: 14),
                  FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? tr('Saving…') : tr('Save auction'))),
                ]),
        ),
      SectionTitle(tr('All months'),
          trailing: Text(tr('{a} of {b} auctions done', {'a': auctions.length, 'b': g.durationMonths}),
              style: TextStyle(color: p.muted, fontSize: 12.5))),
      GlassCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: g.durationMonths > 0 ? auctions.length / g.durationMonths : 0,
              minHeight: 7,
              backgroundColor: p.line,
              color: p.ok,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, c) {
            final w = (c.maxWidth - 16) / 3;
            final byMonth = {for (final a in auctions) a.monthNo: a};
            return Wrap(spacing: 8, runSpacing: 8, children: [
              for (var m = 1; m <= g.durationMonths; m++)
                Builder(builder: (context) {
                  final a = byMonth[m];
                  final now = m == g.currentMonth;
                  return Container(
                    width: w,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: a != null ? p.okSoft : null,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: now ? p.brand : (a != null ? p.ok.withValues(alpha: .45) : p.line), width: now ? 2 : 1),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text('M$m', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                        const Spacer(),
                        Text(monthLabel(g.startDate, m), style: TextStyle(color: p.muted, fontSize: 10.5)),
                      ]),
                      const SizedBox(height: 4),
                      if (a != null) ...[
                        Text(nm(a.memberName, a.memberNameTa), maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        Text(money(a.amount), style: TextStyle(color: p.ok, fontWeight: FontWeight.w700, fontSize: 12)),
                      ] else
                        Text(now ? tr('This month') : (m < g.currentMonth ? tr('Not recorded') : tr('Upcoming')),
                            style: TextStyle(color: now ? p.accentInk : p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
                      Text(tr('each {a}', {'a': money(a?.installment ?? g.monthAmount(m))}), style: TextStyle(color: p.muted, fontSize: 10.5)),
                    ]),
                  );
                }),
            ]);
          }),
        ]),
      ),
      if (auctions.isNotEmpty) SectionTitle(tr('Auction details')),
      for (final a in auctions.reversed)
        GlassCard(
          margin: const EdgeInsets.only(bottom: 10),
          padding: EdgeInsets.zero,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: p.okSoft, borderRadius: BorderRadius.circular(10), border: Border.all(color: p.ok.withValues(alpha: .4))),
                  child: Text('M${a.monthNo}', style: TextStyle(color: p.ok, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () => go(context, MemberDetailScreen(memberId: a.memberId)).then((_) => widget.onChange()),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(nm(a.memberName, a.memberNameTa, a.memberReferredBy), style: TextStyle(color: p.accentInk, fontWeight: FontWeight.w700)),
                      Text(tr('Ticket #{n} · auction on {d}', {'n': a.ticketNo, 'd': fmtDate(a.auctionDate)}), style: TextStyle(color: p.muted, fontSize: 12)),
                    ]),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close, size: 19, color: p.muted),
                  tooltip: tr('Delete'),
                  onPressed: () => _delete(a),
                ),
              ]),
            ),
            Container(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line), bottom: BorderSide(color: p.line))),
              child: Row(children: [
                for (final (label, value, hl) in [
                  (tr('Auction amount'), money(a.amount), false),
                  (tr('Each member pays'), money(a.installment), false),
                  (tr('Paid to winner'), money(a.payout), true),
                ])
                  Expanded(
                    child: Container(
                      color: hl ? p.okSoft : null,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(label, style: TextStyle(color: p.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(value, style: TextStyle(fontWeight: FontWeight.w800, color: hl || label == tr('Each member pays') ? p.ok : null)),
                        ),
                      ]),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                '${money(a.amount)} + ${money(a.commission)} ${tr('commission')} = ${money(a.amount + a.commission)} ÷ ${g.durationMonths} = ${money(a.installment)} ${tr('each')}'
                '${a.winnerDeduction > 0 ? ' · ${tr("winner's own balance {a} cut from payout", {'a': money(a.winnerDeduction)})}' : ''}'
                '${a.note != null && a.note!.isNotEmpty ? '\n${tr('Note')}: ${a.note}' : ''}',
                style: TextStyle(color: p.ink2, fontSize: 12),
              ),
            ),
          ]),
        ),
    ]);
  }
}

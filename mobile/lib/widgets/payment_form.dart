import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../screens/receipt.dart';
import '../theme.dart';
import 'common.dart';

/// Collect a payment.
///
/// Default "Auto": any amount on any day; the server fills the oldest unpaid months first
/// and gives one receipt (members pay the month in small parts and clear the balance later).
/// Or pick a month: amount up to that month's balance (same as the web form).
class PaymentForm extends StatefulWidget {
  final int? groupId;
  final int? enrollmentId;
  final void Function(Payment)? onSaved;
  const PaymentForm({super.key, this.groupId, this.enrollmentId, this.onSaved});

  @override
  State<PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<PaymentForm> {
  List<Group> _groups = [];
  late int? _gid = widget.groupId;
  List<Enrollment> _tickets = [];
  late int? _eid = widget.enrollmentId;
  List<Payment> _history = [];

  static const _auto = 0;
  int _monthNo = _auto;
  final _amount = TextEditingController();
  String _mode = 'cash';
  String _paidOn = today();
  final _note = TextEditingController();

  bool _saving = false;
  String? _error;
  Payment? _saved;
  List<Payment> _savedSplit = []; // month rows of the last auto collection
  double _savedTotal = 0;

  Group? get _group => _groups.where((g) => g.id == _gid).firstOrNull;
  Enrollment? get _ticket => _tickets.where((t) => t.id == _eid).firstOrNull;

  Map<int, double> get _paidByMonth {
    final m = <int, double>{};
    for (final p in _history) {
      m[p.monthNo] = (m[p.monthNo] ?? 0) + p.amount;
    }
    return m;
  }

  /// Everything still unpaid on this ticket, all months.
  double get _remaining {
    final g = _group;
    if (g == null) return 0;
    final paid = _paidByMonth;
    var r = 0.0;
    for (var m = 1; m <= g.durationMonths; m++) {
      final b = g.monthAmount(m) - (paid[m] ?? 0);
      if (b > 0) r += b;
    }
    return r;
  }

  /// Max you can enter: the chosen month's balance, or (auto) everything remaining.
  double get _balance {
    if (_group == null) return 0;
    if (_monthNo == _auto) return _remaining;
    return _group!.monthAmount(_monthNo) - (_paidByMonth[_monthNo] ?? 0);
  }

  /// How an auto amount will be split, oldest month first: [(month, amount)].
  List<(int, double)> _split(double amount) {
    final g = _group;
    if (g == null || amount <= 0) return [];
    final paid = _paidByMonth;
    final out = <(int, double)>[];
    var left = amount;
    for (var m = 1; m <= g.durationMonths && left > 0; m++) {
      final b = g.monthAmount(m) - (paid[m] ?? 0);
      if (b <= 0) continue;
      final take = left < b ? left : b;
      out.add((m, take));
      left -= take;
    }
    return out;
  }

  @override
  void initState() {
    super.initState();
    _loadGroups();
  }

  Future<void> _loadGroups() async {
    try {
      final g = listOf(await api.get('/groups', {'status': 'active'}), Group.fromJson);
      setState(() => _groups = g);
      if (_gid != null) await _loadTickets();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _loadTickets() async {
    final t = listOf(await api.get('/groups/$_gid/members'), Enrollment.fromJson);
    if (!mounted) return;
    setState(() => _tickets = t);
    if (_eid != null) await _loadHistory();
  }

  Future<void> _loadHistory() async {
    final h = listOf(await api.get('/payments', {'enrollment_id': _eid}), Payment.fromJson);
    if (!mounted) return;
    setState(() => _history = h);
    if (_monthNo != _auto) _autoMonth();
  }

  void _autoMonth() {
    final g = _group;
    if (g == null || _eid == null) return;
    var next = 1;
    for (var i = 1; i <= g.durationMonths; i++) {
      if ((_paidByMonth[i] ?? 0) < g.monthAmount(i)) {
        next = i;
        break;
      }
    }
    _setMonth(next);
  }

  void _setMonth(int m) {
    setState(() => _monthNo = m);
    if (m == _auto) return _amount.clear(); // any amount the member gives today
    final b = _balance;
    _amount.text = b > 0 ? (b == b.roundToDouble() ? b.toStringAsFixed(0) : b.toStringAsFixed(2)) : '';
  }

  Future<void> _submit() async {
    final amt = double.tryParse(_amount.text.trim());
    if (_eid == null) return;
    if (amt == null || amt <= 0) return setState(() => _error = tr('Enter an amount'));
    if (amt > _balance) return setState(() => _error = tr('Amount is more than the balance {a}', {'a': money(_balance)}));
    setState(() {
      _saving = true;
      _error = null;
    });
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    try {
      Payment p;
      if (_monthNo == _auto) {
        final r = await api.post('/payments/collect', {
          'enrollment_id': _eid,
          'amount': amt,
          'mode': _mode,
          'paid_on': _paidOn,
          'note': note,
        });
        final rows = listOf(r['payments'], Payment.fromJson);
        p = rows.first;
        _savedSplit = rows;
        _savedTotal = amt;
        _amount.clear();
      } else {
        p = Payment.fromJson(await api.post('/payments', {
          'enrollment_id': _eid,
          'month_no': _monthNo,
          'amount': amt,
          'mode': _mode,
          'paid_on': _paidOn,
          'note': note,
        }));
        _savedSplit = [p];
        _savedTotal = p.amount;
      }
      setState(() => _saved = p);
      _note.clear();
      await _loadTickets();
      widget.onSaved?.call(p);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// "Will be applied: M1 ₹19,500 (completes) · M2 ₹5,500"
  List<Widget> _splitPreview() {
    final p = context.pal;
    final g = _group!;
    final amt = double.tryParse(_amount.text.trim()) ?? 0;
    final parts = _split(amt);
    if (parts.isEmpty) return [];
    final paid = _paidByMonth;
    return [
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.brandSoft,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: p.brand.withValues(alpha: .25)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('Will be applied to:'), style: TextStyle(color: p.ink2, fontSize: 12.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          for (final (m, a) in parts)
            Text(
              'M$m · ${monthLabel(g.startDate, m)}  —  ${money(a)}'
              '${(paid[m] ?? 0) + a >= g.monthAmount(m) ? tr('  ✓ completes the month') : tr('  ({b} still due)', {'b': money(g.monthAmount(m) - (paid[m] ?? 0) - a)})}',
              style: TextStyle(color: p.ink, fontSize: 13),
            ),
        ]),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final g = _group;
    final t = _ticket;
    final paidByMonth = _paidByMonth;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_error != null) Banner2(_error!),
      if (_saved != null)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p.okSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.ok.withValues(alpha: .35)),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Saved {a} — receipt {r}', {'a': money(_savedTotal), 'r': _saved!.batchNo ?? _saved!.receiptNo}),
                    style: TextStyle(color: p.ok, fontWeight: FontWeight.w600)),
                if (_savedSplit.length > 1 || _monthNo == _auto)
                  Text(_savedSplit.map((x) => 'M${x.monthNo} ${money(x.amount)}').join(' · '),
                      style: TextStyle(color: p.ok, fontSize: 12.5)),
              ]),
            ),
            TextButton(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => ReceiptScreen(paymentId: _saved!.id))),
              child: Text(tr('Receipt')),
            ),
          ]),
        ),
      DropdownButtonFormField<int>(
        key: ValueKey('g$_gid${_groups.length}'),
        initialValue: _gid,
        isExpanded: true,
        decoration: InputDecoration(labelText: tr('Chit group')),
        items: [for (final g in _groups) DropdownMenuItem(value: g.id, child: Text(g.name))],
        onChanged: widget.groupId != null
            ? null
            : (v) {
                setState(() {
                  _gid = v;
                  _eid = null;
                  _tickets = [];
                  _history = [];
                  _saved = null;
                });
                _loadTickets();
              },
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<int>(
        key: ValueKey('t$_gid$_eid${_tickets.length}'),
        initialValue: _tickets.any((t) => t.id == _eid) ? _eid : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: tr('Ticket / Member')),
        items: [
          for (final t in _tickets)
            DropdownMenuItem(value: t.id, child: Text('#${t.ticketNo} — ${nm(t.memberName, t.memberNameTa, t.memberReferredBy)} (${t.memberPhone})', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: _gid == null || widget.enrollmentId != null
            ? null
            : (v) {
                setState(() {
                  _eid = v;
                  _history = [];
                  _saved = null;
                });
                _loadHistory();
              },
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<int>(
        key: ValueKey('m$_eid$_monthNo${_history.length}'),
        initialValue: g == null ? null : _monthNo,
        isExpanded: true,
        decoration: InputDecoration(labelText: tr('Month')),
        items: g == null
            ? []
            : [
                DropdownMenuItem(
                  value: _auto,
                  child: Text(tr('Auto — oldest unpaid month first'), style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                for (var m = 1; m <= g.durationMonths; m++)
                  DropdownMenuItem(
                    value: m,
                    enabled: (paidByMonth[m] ?? 0) < g.monthAmount(m),
                    child: Text(
                      'M$m · ${monthLabel(g.startDate, m)} · ${money(g.monthAmount(m))}'
                      '${(paidByMonth[m] ?? 0) >= g.monthAmount(m) ? tr(' ✓ paid') : (paidByMonth[m] ?? 0) > 0 ? tr(' (paid {a})', {'a': plainNum(paidByMonth[m]!)}) : ''}',
                      style: TextStyle(color: (paidByMonth[m] ?? 0) >= g.monthAmount(m) ? p.muted : null),
                    ),
                  ),
              ],
        onChanged: g == null ? null : (v) => _setMonth(v!),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: tr('Amount (₹)'),
          helperText: g == null
              ? null
              : _monthNo == _auto
                  ? tr('Any amount · total remaining {a}', {'a': money(_remaining)})
                  : tr('balance {a}', {'a': money(_balance)}),
        ),
        onChanged: (_) => setState(() {}), // refresh the split preview
      ),
      if (_monthNo == _auto && g != null) ..._splitPreview(),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            isExpanded: true, // long Tamil labels must not overflow
            initialValue: _mode,
            decoration: InputDecoration(labelText: tr('Mode')),
            items: [
              DropdownMenuItem(value: 'cash', child: Text(tr('Cash'))),
              DropdownMenuItem(value: 'upi', child: Text(tr('UPI'))),
              DropdownMenuItem(value: 'bank', child: Text(tr('Bank transfer'))),
              DropdownMenuItem(value: 'cheque', child: Text(tr('Cheque'))),
            ],
            onChanged: (v) => setState(() => _mode = v!),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: DateField(label: tr('Paid on'), value: _paidOn, lastIso: today(), onChanged: (v) => setState(() => _paidOn = v)),
        ),
      ]),
      const SizedBox(height: 12),
      TextField(controller: _note, decoration: InputDecoration(labelText: tr('Note'), hintText: tr('UPI ref no, cheque no, etc.'))),
      if (t != null) ...[
        const SizedBox(height: 12),
        if (t.monthsElapsed > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              tr('This month (M{m}): paid {a} · balance {b}',
                  {'m': t.monthsElapsed, 'a': money(t.currentMonthPaid), 'b': money(t.currentMonthBalance)}),
              style: TextStyle(color: t.currentMonthBalance > 0 ? p.warn : p.ok, fontWeight: FontWeight.w600),
            ),
          ),
        Text.rich(TextSpan(style: TextStyle(color: p.muted), children: [
          TextSpan(text: tr('{name}: paid {a} of {b} till month {m} — ', {'name': nm(t.memberName, t.memberNameTa, t.memberReferredBy), 'a': money(t.totalPaid), 'b': money(t.expected), 'm': t.monthsElapsed})),
          t.due > 0
              ? TextSpan(text: tr('due {a}', {'a': money(t.due)}), style: TextStyle(color: p.danger, fontWeight: FontWeight.w600))
              : TextSpan(text: tr('no dues'), style: TextStyle(color: p.ok, fontWeight: FontWeight.w600)),
        ])),
      ],
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _saving || _eid == null || _balance <= 0 ? null : _submit,
        child: Text(_saving ? tr('Saving…') : tr('Save payment')),
      ),
    ]);
  }
}

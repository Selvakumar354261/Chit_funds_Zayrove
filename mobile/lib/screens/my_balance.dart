import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Add money to (or take it out of) My Balance. Returns true when saved.
Future<bool> showFundEntrySheet(BuildContext context, String kind) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: _FundEntryForm(kind: kind),
    ),
  );
  return ok == true;
}

class _FundEntryForm extends StatefulWidget {
  final String kind; // add | withdraw
  const _FundEntryForm({required this.kind});

  @override
  State<_FundEntryForm> createState() => _FundEntryFormState();
}

class _FundEntryFormState extends State<_FundEntryForm> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _date = today();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    if (amount <= 0) {
      setState(() => _error = tr('Enter amount'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.post('/fund/entries', {
        'kind': widget.kind,
        'amount': amount,
        'entry_date': _date,
        'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final add = widget.kind == 'add';
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(add ? tr('Add money to My Balance') : tr('Take money out of My Balance'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
        if (_error != null) Banner2(_error!),
        TextField(
          controller: _amount,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: tr('Amount (₹)')),
        ),
        const SizedBox(height: 12),
        DateField(label: tr('Date'), value: _date, lastIso: today(), onChanged: (v) => setState(() => _date = v)),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          decoration: InputDecoration(
            labelText: tr('Note (optional)'),
            hintText: add ? tr('e.g. Opening balance, cash in hand') : tr('e.g. Paid rent, bank deposit'),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? tr('Saving…') : add ? tr('Add money') : tr('Take out')),
        ),
      ]),
    );
  }
}

/// My Balance: money I added + commission from auctions − my own installments.
class MyBalanceScreen extends StatefulWidget {
  const MyBalanceScreen({super.key});

  @override
  State<MyBalanceScreen> createState() => _MyBalanceScreenState();
}

class _MyBalanceScreenState extends State<MyBalanceScreen> {
  final _body = GlobalKey<AsyncBodyState<FundSummary>>();

  Future<FundSummary> _load() async => FundSummary.fromJson(await api.get('/fund'));

  static String _kindName(String k) => switch (k) {
        'add' => tr('Added'),
        'withdraw' => tr('Taken out'),
        'commission' => tr('Commission'),
        _ => tr('My installment'),
      };

  Future<void> _entry(String kind) async {
    if (await showFundEntrySheet(context, kind)) _body.currentState?.reload();
  }

  Future<void> _delete(FundItem h) async {
    if (!await confirmDialog(context, tr('Delete this entry of {a}?', {'a': money(h.amount.abs())}), confirmText: tr('Delete'), danger: true)) {
      return;
    }
    try {
      await api.delete('/fund/entries/${h.id}');
      _body.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SubPage(
      title: tr('My Balance'),
      body: AsyncBody<FundSummary>(
        key: _body,
        load: _load,
        builder: (context, f, reload) {
          Widget part(String label, double v, bool plus) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(child: Text(label, style: TextStyle(color: p.ink2))),
                  Text('${plus ? '+' : '−'} ${money(v)}',
                      style: TextStyle(color: plus ? p.ok : p.danger, fontWeight: FontWeight.w700)),
                ]),
              );
          return PageList(children: [
            GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Current balance'), style: TextStyle(color: p.ink2, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(money(f.balance),
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: f.balance < 0 ? p.danger : p.ink)),
                const SizedBox(height: 10),
                part(tr('Money added'), f.added, true),
                part(tr('Commission earned'), f.commission, true),
                if (f.commissionPending > 0)
                  Text(tr('{a} more as members pay in full', {'a': money(f.commissionPending)}),
                      style: TextStyle(color: p.muted, fontSize: 12)),
                part(tr('My installments paid'), f.ownPaid, false),
                part(tr('Money taken out'), f.withdrawn, false),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: FilledButton(onPressed: () => _entry('add'), child: Text(tr('+ Add money')))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton(onPressed: () => _entry('withdraw'), child: Text(tr('− Take out')))),
                ]),
              ]),
            ),
            const SizedBox(height: 10),
            Text(
              f.selfName != null
                  ? tr('Your customer record: {n} — installments paid on its tickets are taken from this balance.', {'n': f.selfName})
                  : tr('To take your own group installments out of this balance, tick "This is me (admin)" on your customer record.'),
              style: TextStyle(color: p.muted, fontSize: 12.5),
            ),
            SectionTitle(tr('History')),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: f.history.isEmpty
                  ? EmptyBox(tr('Nothing yet. Add your opening balance with "+ Add money".'))
                  : Rows(children: [
                      for (final h in f.history)
                        InfoRow(
                          title: h.title,
                          subtitle: '${fmtDate(h.date)} · ${_kindName(h.kind)}${h.detail.isNotEmpty ? '\n${h.detail}' : ''}',
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text('${h.amount >= 0 ? '+' : '−'} ${money(h.amount.abs())}',
                                style: TextStyle(color: h.amount >= 0 ? p.ok : p.danger, fontWeight: FontWeight.w700)),
                            if (h.kind == 'add' || h.kind == 'withdraw')
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.delete_outline, size: 19, color: p.danger),
                                tooltip: tr('Delete'),
                                onPressed: () => _delete(h),
                              ),
                          ]),
                        ),
                    ]),
            ),
          ]);
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/payment_form.dart';
import 'dashboard.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  String _from = monthStart();
  String _to = today();
  final _body = GlobalKey<AsyncBodyState<List<Payment>>>();

  Future<List<Payment>> _load() async =>
      listOf(await api.get('/payments', {'from_date': _from, 'to_date': _to}), Payment.fromJson);

  Future<void> _delete(Payment p) async {
    if (!await confirmDialog(context, tr('Delete receipt {r} ({a})?', {'r': p.receiptNo, 'a': money(p.amount)}),
        confirmText: tr('Delete'), danger: true)) {
      return;
    }
    try {
      await api.delete('/payments/${p.id}');
      _body.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AsyncBody<List<Payment>>(
      key: _body,
      load: _load,
      builder: (context, list, reload) {
        final total = list.fold<double>(0, (s, x) => s + x.amount);
        return PageList(children: [
          SectionTitle(tr('Collect payment')),
          GlassCard(child: PaymentForm(onSaved: (_) => reload())),
          SectionTitle(tr('Payment history')),
          Row(children: [
            Expanded(child: DateField(label: tr('From'), value: _from, onChanged: (v) {
              setState(() => _from = v);
              reload();
            })),
            const SizedBox(width: 10),
            Expanded(child: DateField(label: tr('To'), value: _to, onChanged: (v) {
              setState(() => _to = v);
              reload();
            })),
          ]),
          const SizedBox(height: 10),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: list.isEmpty
                ? EmptyBox(tr('No payments in this period'))
                : Column(children: [
                    Rows(children: [
                      for (final pay in list)
                        PaymentRow(
                          pay,
                          trailingExtra: IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: tr('Delete'),
                            icon: Icon(Icons.delete_outline, size: 19, color: p.danger),
                            onPressed: () => _delete(pay),
                          ),
                        ),
                    ]),
                    Divider(height: 1, color: p.line),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(children: [
                        Expanded(child: Text(tr('Total ({n})', {'n': list.length}), style: const TextStyle(fontWeight: FontWeight.w700))),
                        Text(money(total), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ]),
          ),
        ]);
      },
    );
  }
}

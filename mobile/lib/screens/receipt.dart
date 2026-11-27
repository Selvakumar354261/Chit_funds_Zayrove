import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../pdf.dart';
import '../widgets/common.dart';

/// Paper-white receipt (like the web), with Print / Share as PDF.
class ReceiptScreen extends StatelessWidget {
  final int paymentId;
  const ReceiptScreen({super.key, required this.paymentId});

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: tr('Receipt'),
      body: AsyncBody<List<Payment>>(
        // a collection spread over several months: load all its month rows (one receipt)
        load: () async {
          final p = Payment.fromJson(await api.get('/payments/$paymentId'));
          if (p.batchNo == null) return [p];
          return listOf(await api.get('/payments/batch/${p.batchNo}'), Payment.fromJson);
        },
        builder: (context, all, _) {
          const ink = Color(0xFF14203A);
          const muted = Color(0xFF61708A);
          final p = all.first;
          final total = all.fold<double>(0, (s, x) => s + x.amount);
          final rows = <(String, String)>[
            (tr('Receipt No'), p.batchNo ?? p.receiptNo ?? '-'),
            (tr('Date'), fmtDate(p.paidOn)),
            (tr('Member'), nm(p.memberName, p.memberNameTa, p.memberReferredBy)),
            (tr('Phone'), p.memberPhone),
            (tr('Group'), p.groupName),
            (tr('Ticket No'), '#${p.ticketNo}'),
            if (all.length == 1) (tr('Installment'), tr('Month {n}', {'n': p.monthNo})),
            (tr('Mode'), modeName(p.mode)),
            if (p.note != null && p.note!.isNotEmpty) (tr('Note'), p.note!),
          ];
          return PageList(children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 30, offset: Offset(0, 12))],
              ),
              child: DefaultTextStyle(
                style: const TextStyle(color: ink, fontSize: 14),
                child: Column(children: [
                  Image.asset('assets/logo.png', width: 110),
                  const SizedBox(height: 8),
                  Text(businessName, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text(businessLine, style: TextStyle(color: muted)),
                  const SizedBox(height: 10),
                  Text(tr('PAYMENT RECEIPT'), style: TextStyle(fontWeight: FontWeight.w600, color: muted)),
                  const Divider(color: Color(0xFFC5CFDD), height: 24),
                  for (final (k, v) in rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        Expanded(child: Text(k)),
                        Flexible(
                          child: Text(v,
                              textAlign: TextAlign.right,
                              style: TextStyle(fontWeight: k == tr('Receipt No') ? FontWeight.w700 : FontWeight.w400)),
                        ),
                      ]),
                    ),
                  if (all.length > 1) ...[
                    const Divider(color: Color(0xFFC5CFDD), height: 20),
                    for (final x in all)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          Expanded(child: Text('${tr('Installment')} · ${tr('Month {n}', {'n': x.monthNo})}')),
                          Text(money(x.amount)),
                        ]),
                      ),
                  ],
                  const SizedBox(height: 14),
                  Text(money(total), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                  const Divider(color: Color(0xFFC5CFDD), height: 28),
                  const SizedBox(height: 28),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(tr('Member signature'), style: TextStyle(color: muted, fontSize: 12)),
                    Text(tr('Authorised signature'), style: TextStyle(color: muted, fontSize: 12)),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => printReceipt(all),
              icon: const Icon(Icons.print_outlined),
              label: Text(tr('Print / Share PDF')),
            ),
          ]);
        },
      ),
    );
  }
}

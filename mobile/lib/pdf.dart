import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'format.dart';
import 'i18n.dart';
import 'models.dart';

// The built-in PDF font has no ₹ glyph, so PDFs print "Rs." instead.
String _m(num v) => money(v).replaceAll('₹', 'Rs. ');

Future<pw.MemoryImage> _logo() async =>
    pw.MemoryImage((await rootBundle.load('assets/logo.png')).buffer.asUint8List());

/// Opens the system print / share sheet (save as PDF, WhatsApp, printer…).
Future<void> _open(String name, Future<Uint8List> Function(PdfPageFormat) build) =>
    Printing.layoutPdf(name: name, onLayout: build);

/// [all]: the month rows of one collection (usually just one).
Future<void> printReceipt(List<Payment> all) => _open('Receipt ${all.first.batchNo ?? all.first.receiptNo}', (format) async {
      final p = all.first;
      final total = all.fold<double>(0, (s, x) => s + x.amount);
      final logo = await _logo();
      final doc = pw.Document();
      final rows = <(String, String)>[
        ('Receipt No', p.batchNo ?? p.receiptNo ?? '-'),
        ('Date', fmtDateEn(p.paidOn)),
        ('Member', withRef(p.memberName, p.memberReferredBy)),
        ('Phone', p.memberPhone),
        ('Group', p.groupName),
        ('Ticket No', '#${p.ticketNo}'),
        if (all.length == 1) ('Installment', 'Month ${p.monthNo}') else for (final x in all) ('Installment · Month ${x.monthNo}', _m(x.amount)),
        ('Mode', modeLabel[p.mode] ?? p.mode),
        if (p.note != null && p.note!.isNotEmpty) ('Note', p.note!),
      ];
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => pw.Column(children: [
          pw.Image(logo, width: 90),
          pw.SizedBox(height: 6),
          pw.Text(businessName, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.Text(businessLine, style: const pw.TextStyle(color: PdfColors.grey700)),
          pw.SizedBox(height: 8),
          pw.Text('PAYMENT RECEIPT', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.Divider(borderStyle: pw.BorderStyle.dashed),
          for (final (k, v) in rows)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              child: pw.Row(children: [
                pw.Expanded(child: pw.Text(k)),
                pw.Text(v, style: k == 'Receipt No' ? pw.TextStyle(fontWeight: pw.FontWeight.bold) : null),
              ]),
            ),
          pw.SizedBox(height: 12),
          pw.Text(_m(total), style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Divider(borderStyle: pw.BorderStyle.dashed),
          pw.SizedBox(height: 36),
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text('Member signature', style: const pw.TextStyle(color: PdfColors.grey700)),
            pw.Text('Authorised signature', style: const pw.TextStyle(color: PdfColors.grey700)),
          ]),
        ]),
      ));
      return doc.save();
    });

/// Generic report: title, a few summary lines, then one or more tables.
Future<void> printReport({
  required String title,
  List<String> summary = const [],
  required List<(String?, List<String>, List<List<String>>)> tables, // (heading, headers, rows)
  bool landscape = false,
}) =>
    _open(title, (format) async {
      final logo = await _logo();
      final doc = pw.Document();
      doc.addPage(pw.MultiPage(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (_) => pw.Row(children: [
          pw.Image(logo, width: 40),
          pw.SizedBox(width: 10),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(businessName, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.Text(title, style: const pw.TextStyle(color: PdfColors.grey700)),
          ]),
          pw.Spacer(),
          pw.Text(fmtDateEn(today()), style: const pw.TextStyle(color: PdfColors.grey700)),
        ]),
        build: (_) => [
          pw.SizedBox(height: 12),
          for (final s in summary) pw.Text(s),
          for (final (heading, headers, rows) in tables) ...[
            pw.SizedBox(height: 14),
            if (heading != null)
              pw.Text(heading, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            rows.isEmpty
                ? pw.Text('No records', style: const pw.TextStyle(color: PdfColors.grey600))
                : pw.TableHelper.fromTextArray(
                    headers: headers,
                    data: rows,
                    headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
                    cellStyle: const pw.TextStyle(fontSize: 9),
                    headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    cellAlignments: {for (var i = 1; i < headers.length; i++) i: pw.Alignment.centerRight},
                  ),
          ],
        ],
      ));
      return doc.save();
    });

Future<void> printStatement(Statement s) {
  final m = s.member;
  return printReport(
    title: 'Member statement — ${m.name} (${m.memberCode ?? ''})',
    summary: [
      'Phone: ${m.phone}',
      'Address: ${m.address ?? '-'}',
      'Total paid: ${_m(s.totalPaid)}    Total due: ${_m(s.totalDue)}',
    ],
    tables: [
      for (final t in s.tickets)
        (
          '${t.groupName} · Ticket #${t.ticketNo} — paid ${_m(t.totalPaid)} of ${_m(t.expected)}, due ${_m(t.due)}',
          ['Receipt', 'Date', 'Month', 'Mode', 'Amount'],
          [
            for (final p in t.payments)
              [p.receiptNo ?? '', fmtDateEn(p.paidOn), 'M${p.monthNo}', modeLabel[p.mode] ?? p.mode, _m(p.amount)]
          ],
        ),
    ],
  );
}

Future<void> printLedger(Ledger l) {
  final g = l.group;
  return printReport(
    title: 'Ledger — ${g.name}',
    landscape: true,
    summary: ['${_m(g.chitValue)} · ${g.durationMonths} months · ${_m(g.monthlyAmount)}/month'],
    tables: [
      (
        null,
        ['Ticket / Member', for (final m in l.months) 'M$m', 'Paid', 'Due'],
        [
          for (final r in l.rows)
            [
              '#${r.ticketNo} ${withRef(r.memberName, r.memberReferredBy)}',
              for (final m in l.months) (r.months['$m'] ?? 0) > 0 ? plainNum(r.months['$m']!) : '',
              _m(r.totalPaid),
              r.due > 0 ? _m(r.due) : '-',
            ],
          [
            'Total',
            for (final m in l.months) (l.monthTotals['$m'] ?? 0) > 0 ? plainNum(l.monthTotals['$m']!) : '',
            _m(g.totalCollected),
            _m(g.totalDue),
          ],
        ],
      ),
    ],
  );
}

Future<void> printDues(DuesReport r, String groupLabel) => printReport(
      title: 'Pending dues — $groupLabel',
      summary: ['Total pending: ${_m(r.totalDue)}    Tickets with dues: ${r.items.length}'],
      tables: [
        (
          null,
          ['Member', 'Phone', 'Group / Ticket', 'Monthly', 'Expected', 'Paid', 'Due', 'Months'],
          [
            for (final e in r.items)
              [
                withRef(e.memberName, e.memberReferredBy),
                e.memberPhone,
                '${e.groupName} #${e.ticketNo}',
                _m(e.monthlyAmount),
                _m(e.expected),
                _m(e.totalPaid),
                _m(e.due),
                (e.due / e.monthlyAmount).toStringAsFixed(1),
              ]
          ],
        ),
      ],
    );

Future<void> printCollections(CollectionsReport r, String from, String to, String groupLabel) => printReport(
      title: 'Collections — $groupLabel (${fmtDateEn(from)} to ${fmtDateEn(to)})',
      summary: [
        'Total collected: ${_m(r.total)}    Receipts: ${r.count}',
        r.byMode.entries.map((e) => '${modeLabel[e.key] ?? e.key}: ${_m(e.value)}').join('    '),
      ],
      tables: [
        ('Day-wise', ['Date', 'Amount'], [for (final e in r.byDay.entries) [fmtDateEn(e.key), _m(e.value)]]),
        ('Group-wise', ['Group', 'Amount'], [for (final e in r.byGroup.entries) [e.key, _m(e.value)]]),
        (
          'All receipts',
          ['Receipt', 'Date', 'Member', 'Group / Ticket', 'Month', 'Mode', 'Amount'],
          [
            for (final p in r.payments)
              [
                p.receiptNo ?? '',
                fmtDateEn(p.paidOn),
                withRef(p.memberName, p.memberReferredBy),
                '${p.groupName} #${p.ticketNo}',
                'M${p.monthNo}',
                modeLabel[p.mode] ?? p.mode,
                _m(p.amount),
              ]
          ],
        ),
      ],
    );

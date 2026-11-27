import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../pdf.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/file_viewer.dart';
import '../widgets/member_form.dart';
import 'group_detail.dart';
import 'receipt.dart';

class MemberDetailScreen extends StatefulWidget {
  final int memberId;
  const MemberDetailScreen({super.key, required this.memberId});

  @override
  State<MemberDetailScreen> createState() => _MemberDetailScreenState();
}

class _MemberDetailScreenState extends State<MemberDetailScreen> {
  final _body = GlobalKey<AsyncBodyState<Statement>>();

  Future<Statement> _load() async => Statement.fromJson(await api.get('/reports/members/${widget.memberId}/statement'));

  Future<void> _delete(Member m) async {
    if (!await confirmDialog(context, tr('Delete {name}?', {'name': nm(m.name, m.nameTa, m.referredBy)}), confirmText: tr('Delete'), danger: true)) return;
    try {
      await api.delete('/members/${m.id}');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SubPage(
      title: tr('Member'),
      body: AsyncBody<Statement>(
        key: _body,
        load: _load,
        builder: (context, s, reload) {
          final m = s.member;
          return PageList(children: [
            GlassCard(
              padding: EdgeInsets.zero,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // ---- header: photo, name (referrer), customer ID, phone, member since
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [p.brandSoft, p.brandSoft.withValues(alpha: 0)]),
                    border: Border(bottom: BorderSide(color: p.line)),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      MemberAvatar(memberId: m.id, name: nm(m.name, m.nameTa), photo: m.photoFile, size: 72),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(nm(m.name, m.nameTa, m.referredBy),
                              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.2)),
                          if (m.memberCode != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: p.brandSoft,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: p.brand.withValues(alpha: .35)),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(tr('CUSTOMER ID').toUpperCase(),
                                    style: TextStyle(color: p.muted, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 1)),
                                const SizedBox(width: 8),
                                Text(m.memberCode!,
                                    style: TextStyle(color: p.accentInk, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: 1)),
                              ]),
                            ),
                          ],
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      _Chip(icon: Icons.call_outlined, text: m.phone, onTap: () => callPhone(m.phone)),
                      if (m.createdAt != null)
                        _Chip(
                          icon: Icons.calendar_today_outlined,
                          text: tr('Member since {d}', {'d': fmtDate(m.createdAt!.substring(0, 10))}),
                        ),
                    ]),
                  ]),
                ),
                // ---- details
                _DetailRow(
                  icon: Icons.badge_outlined,
                  label: tr('ID document'),
                  child: m.idDocType == null
                      ? Pill(tr('Missing'), color: p.danger, bg: p.dangerSoft)
                      : Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
                          Text('${docName(m.idDocType)} · ${m.idDocNumber ?? ''}',
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          if (m.idDocFile != null)
                            InkWell(
                              onTap: () => openMemberFile(context, m.id, 'id_doc', tr('ID document')),
                              child: Pill(tr('View copy'), color: p.brand, bg: p.brandSoft),
                            )
                          else
                            Pill(tr('No copy'), color: p.danger, bg: p.dangerSoft),
                        ]),
                ),
                _DetailRow(
                  icon: Icons.receipt_long_outlined,
                  label: tr('Cheque leaf'),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: m.chequeLeaf
                        ? Pill(m.chequeNo != null ? tr('Collected · #{n}', {'n': m.chequeNo}) : tr('Collected '),
                            color: p.ok, bg: p.okSoft)
                        : Pill(tr('Not collected'), color: p.muted, bg: p.line),
                  ),
                ),
                _DetailRow(
                  icon: Icons.location_on_outlined,
                  label: tr('Address'),
                  last: true,
                  child: Text(m.address ?? '—', style: TextStyle(color: p.ink2)),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () => printStatement(s),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: Text(tr('Statement')),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await go<Member>(context, MemberFormPage(member: m));
                  reload();
                },
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(tr('Edit')),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: p.danger, side: BorderSide(color: p.danger.withValues(alpha: .4))),
                onPressed: () => _delete(m),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(tr('Delete')),
              ),
            ]),
            const SizedBox(height: 12),
            StatGrid(children: [
              StatTile(label: tr('Tickets'), value: '${m.tickets}'),
              StatTile(label: tr('Total paid'), value: money(s.totalPaid), tone: Tone.good),
              StatTile(label: tr('Total due'), value: money(s.totalDue), tone: Tone.warn),
            ]),
            if (s.tickets.isEmpty) GlassCard(child: EmptyBox(tr('Not part of any chit group yet.'))),
            for (final t in s.tickets)
              GlassCard(
                margin: const EdgeInsets.only(bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => go(context, GroupDetailScreen(groupId: t.groupId)).then((_) => reload()),
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: t.groupName, style: TextStyle(color: p.accentInk, fontWeight: FontWeight.w700)),
                          TextSpan(text: tr(' · Ticket #{n}', {'n': t.ticketNo}), style: const TextStyle(fontWeight: FontWeight.w600)),
                        ])),
                      ),
                    ),
                    t.due > 0
                        ? Text(tr('Due {a}', {'a': money(t.due)}), style: TextStyle(color: p.danger, fontWeight: FontWeight.w700))
                        : Text(tr('No dues'), style: TextStyle(color: p.ok, fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 10),
                  _TicketKpis(t),
                  const SizedBox(height: 10),
                  if (t.auctionMonth != null)
                    _AuctionBreakdown(t, name: nm(m.name, m.nameTa))
                  else
                    Text(tr('Chit not taken yet'), style: TextStyle(color: p.muted, fontSize: 13)),
                  if (t.monthRows.isNotEmpty) ...[
                    _SectionLabel(tr('Month by month')),
                    _MonthTable(t),
                  ],
                  _SectionLabel(tr('Payments (receipts)')),
                  if (t.payments.isEmpty)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(tr('No payments'), style: TextStyle(color: p.muted)))
                  else
                    Rows(children: [
                      for (final pay in t.payments)
                        InfoRow(
                          onTap: () => go(context, ReceiptScreen(paymentId: pay.id)),
                          title: '${pay.receiptNo ?? ''} · M${pay.monthNo}',
                          subtitle: '${fmtDate(pay.paidOn)} · ${modeName(pay.mode)}'
                              '${pay.note != null && pay.note!.isNotEmpty ? ' · ${pay.note}' : ''}',
                          trailing: Text(money(pay.amount), style: TextStyle(color: p.ok, fontWeight: FontWeight.w700)),
                        ),
                    ]),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}


class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onTap;
  const _Chip({required this.icon, required this.text, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: onTap != null ? p.brand.withValues(alpha: .4) : p.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: onTap != null ? p.brand : p.muted),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: onTap != null ? p.brand : p.ink2)),
        ]),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget child;
  final bool last;
  const _DetailRow({required this.icon, required this.label, required this.child, this.last = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: p.line))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: p.brandSoft, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 19, color: p.brand),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label.toUpperCase(),
                style: TextStyle(color: p.muted, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: .8)),
            const SizedBox(height: 4),
            child,
          ]),
        ),
      ]),
    );
  }
}


/// Small section heading inside a ticket card.
class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(text.toUpperCase(),
            style: TextStyle(color: context.pal.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .8)),
      );
}

/// Running month · to pay so far · paid · balance (or advance).
class _TicketKpis extends StatelessWidget {
  final Enrollment t;
  const _TicketKpis(this.t);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget box(String label, String value, Color? c) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: p.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, maxLines: 2, style: TextStyle(color: p.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: TextStyle(color: c, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        );
    final adv = t.advance > 0;
    return Column(children: [
      Row(children: [
        box(tr('Running month'), 'M${t.monthsElapsed}${t.durationMonths != null ? ' / ${t.durationMonths}' : ''}', null),
        const SizedBox(width: 8),
        box(tr('Total to pay so far'), money(t.expected), null),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        box(tr('Total paid'), money(t.totalPaid), p.ok),
        const SizedBox(width: 8),
        box(adv ? tr('Paid extra (advance)') : tr('Balance to pay'), money(adv ? t.advance : t.due), t.due > 0 ? p.danger : p.ok),
      ]),
    ]);
  }
}

/// Month by month: what had to be paid, what was paid, what is left.
class _MonthTable extends StatelessWidget {
  final Enrollment t;
  const _MonthTable(this.t);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Rows(children: [
      for (final r in t.monthRows)
        Builder(builder: (context) {
          final future = r.monthNo > t.monthsElapsed;
          final extra = r.paid - r.amount;
          final (String, Color) st = future
              ? (r.paid > 0 ? tr('Paid in advance') : tr('Not started'), p.brand)
              : extra > 0
                  ? (tr('Paid · {a} extra', {'a': money(extra)}), p.ok)
                  : r.balance <= 0
                      ? (tr('Paid'), p.ok)
                      : r.paid > 0
                          ? (tr('Part paid'), p.warn)
                          : (tr('Not paid'), p.danger);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: 'M${r.monthNo} ', style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (t.groupStartDate != null) TextSpan(text: monthLabel(t.groupStartDate!, r.monthNo), style: TextStyle(color: p.muted, fontSize: 12)),
                    if (r.wonHere) TextSpan(text: '  ${tr('TOOK CHIT')}', style: TextStyle(color: p.ok, fontSize: 11, fontWeight: FontWeight.w800)),
                    if (!r.wonHere && r.isAuctionMonth) TextSpan(text: '  ${tr('(auction month)')}', style: TextStyle(color: p.muted, fontSize: 11)),
                  ])),
                  const SizedBox(height: 2),
                  Text(tr('To pay {a} · paid {b}', {'a': money(r.amount), 'b': money(r.paid)}), style: TextStyle(color: p.ink2, fontSize: 12)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Pill(st.$1, color: st.$2, bg: st.$2.withValues(alpha: .1)),
                if (r.balance > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(future ? tr('{a} later', {'a': money(r.balance)}) : tr('bal {a}', {'a': money(r.balance)}),
                        style: TextStyle(color: future ? p.muted : p.danger, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ),
              ]),
            ]),
          );
        }),
    ]);
  }
}

/// How the winner's auction was settled, as plain numbered steps.
class _AuctionBreakdown extends StatelessWidget {
  final Enrollment t;
  final String name;
  const _AuctionBreakdown(this.t, {required this.name});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final m = t.auctionMonth!;
    final amount = t.auctionAmount ?? 0;
    final total = amount + t.auctionCommission;
    final members = t.auctionInstallment > 0 ? (total / t.auctionInstallment).round() : 0;

    Widget step(int n, String title, String body, String value, Color? c, {bool last = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: last ? p.okSoft : null,
            border: last ? null : Border(bottom: BorderSide(color: p.line)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: last ? p.ok : p.brandSoft),
              child: Text('$n', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: last ? Colors.white : p.accentInk)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(height: 2),
                Text(body, style: TextStyle(color: p.ink2, fontSize: 12.5)),
                const SizedBox(height: 4),
                Text(value, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: last ? 20 : 15)),
              ]),
            ),
          ]),
        );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: p.ok.withValues(alpha: .35))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          color: p.okSoft,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('{n} took the chit in month {m} for {a}', {'n': name, 'm': m, 'a': money(amount)}),
                style: TextStyle(color: p.ok, fontWeight: FontWeight.w700)),
            Text(tr('Auction on {d} · {n} received {a}', {'d': t.auctionDate != null ? fmtDate(t.auctionDate!) : '—', 'n': name, 'a': money(t.auctionPayout)}),
                style: TextStyle(color: p.ink2, fontSize: 12)),
          ]),
        ),
        step(1, tr('Auction'), tr('{n} took the chit for {a}.', {'n': name, 'a': money(amount)}), money(amount), null),
        step(2, tr('Month {m} installment for everyone', {'m': m}),
            tr('{a} + {c} commission = {t}, divided by {k} members.', {'a': money(amount), 'c': money(t.auctionCommission), 't': money(total), 'k': members}),
            tr('{a} each', {'a': money(t.auctionInstallment)}), p.ok),
        step(3, tr("{n}'s own month {m} installment", {'n': name, 'm': m}),
            t.auctionPaidBefore > 0
                ? tr('Already paid {p}, so the balance {b} was cut from the chit money.', {'p': money(t.auctionPaidBefore), 'b': money(t.auctionDeduction)})
                : tr('Nothing was paid before, so the full {b} was cut from the chit money.', {'b': money(t.auctionDeduction)}),
            '− ${money(t.auctionDeduction)}', p.danger),
        step(4, tr('Money given to {n}', {'n': name}), '${money(amount)} − ${money(t.auctionDeduction)}', money(t.auctionPayout), p.ok, last: true),
      ]),
    );
  }
}

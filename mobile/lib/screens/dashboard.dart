import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/payment_form.dart';
import 'group_detail.dart';
import 'member_detail.dart';
import 'my_balance.dart';
import 'reports.dart';
import 'receipt.dart';

const segColors = [Color(0xFF6D6DF5), Color(0xFF60A5FA), Color(0xFF5EEAD4), Color(0xFF8B8BFF), Color(0xFF38BDF8), Color(0xFFA78BFA)];

double _pct(double part, double whole) => whole > 0 ? part / whole * 100 : 0;

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _body = GlobalKey<AsyncBodyState<(DashboardData, List<Group>, FundSummary, DuesReport)>>();

  Future<(DashboardData, List<Group>, FundSummary, DuesReport)> _load() async {
    final r = await Future.wait([api.get('/reports/dashboard'), api.get('/groups'), api.get('/fund'), api.get('/reports/dues')]);
    return (DashboardData.fromJson(r[0]), listOf(r[1], Group.fromJson), FundSummary.fromJson(r[2]), DuesReport.fromJson(r[3]));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      // round floating "+" at the bottom right → Collect payment
      floatingActionButton: FloatingActionButton(
        heroTag: 'collectPayment',
        tooltip: tr('Collect payment'),
        // green + round comes from floatingActionButtonTheme in theme.dart
        onPressed: () async {
          await go(context, SubPage(title: tr('Collect payment'), body: _CollectBody()));
          _body.currentState?.reload();
        },
        child: const Icon(Icons.add, size: 28),
      ),
      body: _dashboard(),
    );
  }

  Widget _dashboard() {
    return AsyncBody<(DashboardData, List<Group>, FundSummary, DuesReport)>(
      key: _body,
      load: _load,
      builder: (context, data, reload) {
        final (d, groups, fund, dues) = data;
        final p = context.pal;
        final active = groups.where((g) => g.isActive).toList();
        final collected = groups.fold<double>(0, (s, g) => s + g.totalCollected);
        final rate = _pct(collected, collected + d.totalDue);
        final chitTotal = groups.fold<double>(0, (s, g) => s + g.chitValue);

        return PageList(children: [
          Text(fmtDate(today()), style: TextStyle(color: p.muted)),
          const SizedBox(height: 14),
          _BalanceCard(fund: fund, onChanged: reload),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: _Kpi(
                label: tr('This Month'),
                live: true,
                value: money(d.collectedThisMonth),
                meta: (money(d.collectedToday), tr(' collected today'), false),
                art: _WaveArt(colors: [p.brand, p.sky], dotted: true),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DuesKpi(dues: dues, onOpen: reload),
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: _Kpi(
                label: tr('Active Groups'),
                value: '${d.activeGroups}',
                meta: ('', tr('{n} groups in total', {'n': d.totalGroups}), false),
                art: _WaveArt(colors: [p.ok, p.ok], dotted: false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Kpi(
                label: tr('Pending Dues'),
                value: money(d.totalDue),
                meta: ('${rate.toStringAsFixed(1)}%', tr(' collection rate'), rate < 50),
                art: _WaveArt(colors: [p.muted, p.brand], dotted: true),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(tr('Chit Value by Group'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                Pill(tr('{n} active', {'n': active.length}), color: p.ink2, bg: p.line),
              ]),
              const SizedBox(height: 16),
              Center(
                child: SizedBox(
                  width: 190,
                  height: 190,
                  child: CustomPaint(
                    painter: _DonutPainter([for (final g in groups) g.chitValue], p.line),
                    child: Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(money(chitTotal), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                        Text(tr('Total Chit Value'), style: TextStyle(color: p.ink2, fontSize: 12)),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (groups.isEmpty) Text(tr('No groups yet'), style: TextStyle(color: p.muted)),
              for (final (i, g) in groups.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: segColors[i % segColors.length], shape: BoxShape.circle)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    Text(money(g.chitValue), style: TextStyle(color: p.ink2)),
                    SizedBox(
                      width: 58,
                      child: Text('${_pct(g.chitValue, chitTotal).toStringAsFixed(1)}%',
                          textAlign: TextAlign.right, style: TextStyle(color: p.ink2)),
                    ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text(tr('Group Collection Progress'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                Pill(tr('Collected / Due'), color: p.ink2, bg: p.line),
              ]),
              const SizedBox(height: 14),
              if (active.isEmpty) Text(tr('No active groups'), style: TextStyle(color: p.muted)),
              for (final g in active)
                InkWell(
                  onTap: () => go(context, GroupDetailScreen(groupId: g.id)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(g.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('  · M${g.currentMonth}/${g.durationMonths}', style: TextStyle(color: p.muted, fontSize: 12)),
                        const Spacer(),
                        Text('${money(g.totalCollected)} / ${money(g.totalCollected + g.totalDue)}',
                            style: TextStyle(color: p.ink2, fontSize: 12.5)),
                      ]),
                      const SizedBox(height: 8),
                      _Bar(_pct(g.totalCollected, g.totalCollected + g.totalDue) / 100),
                    ]),
                  ),
                ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.line.withValues(alpha: p.line.a * 2)),
                ),
                child: Row(children: [
                  Expanded(child: Text(tr('Overall Collection Rate'))),
                  Text('${rate.toStringAsFixed(1)}%', style: TextStyle(color: p.mint, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
          ),
          SectionTitle(tr('Recent Payments')),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: d.recentPayments.isEmpty
                ? EmptyBox(tr('No payments yet'))
                : Rows(children: [
                    for (final pay in d.recentPayments) PaymentRow(pay),
                  ]),
          ),
          const SizedBox(height: 70), // room so the floating + doesn't cover the last row
        ]);
      },
    );
  }
}

class _CollectBody extends StatelessWidget {
  const _CollectBody();

  @override
  Widget build(BuildContext context) =>
      const PageList(children: [GlassCard(child: PaymentForm())]);
}

/// One payment line: receipt no, member, group/ticket, month, mode, amount. Tap → receipt.
class PaymentRow extends StatelessWidget {
  final Payment p;
  final Widget? trailingExtra;
  const PaymentRow(this.p, {super.key, this.trailingExtra});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return InfoRow(
      onTap: () => go(context, ReceiptScreen(paymentId: p.id)),
      title: nm(p.memberName, p.memberNameTa, p.memberReferredBy),
      subtitle: '${p.receiptNo ?? ''} · ${fmtDate(p.paidOn)}\n${p.groupName} #${p.ticketNo} · M${p.monthNo} · ${modeName(p.mode)}',
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(money(p.amount), style: TextStyle(fontWeight: FontWeight.w700, color: pal.ok)),
        if (trailingExtra != null) trailingExtra!,
      ]),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final (String, String, bool) meta; // (bold part, rest, bad?)
  final Widget art;
  final bool live;
  const _Kpi({required this.label, required this.value, required this.meta, required this.art, this.live = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GlassCard(
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 182,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 0),
            child: Row(children: [
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis)),
              if (live) Pill(tr('Live'), color: p.ok, bg: p.okSoft),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: meta.$1, style: TextStyle(color: meta.$3 ? p.danger : p.ok, fontWeight: FontWeight.w700)),
                TextSpan(text: meta.$2),
              ]),
              style: TextStyle(color: p.muted, fontSize: 11.5),
              maxLines: 2,
            ),
          ),
          const Spacer(),
          SizedBox(height: 58, width: double.infinity, child: art),
        ]),
      ),
    );
  }
}

/// Decorative wave (card artwork, not a data series) — same as the web.
class _WaveArt extends StatelessWidget {
  final List<Color> colors;
  final bool dotted;
  const _WaveArt({required this.colors, required this.dotted});

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _WavePainter(colors, dotted));
}

class _WavePainter extends CustomPainter {
  final List<Color> colors;
  final bool dotted;
  _WavePainter(this.colors, this.dotted);

  Offset _pt(Size s, double t) => Offset(t * s.width, s.height * (.55 - .38 * math.sin(t * 2 * math.pi * 1.15 + .4)));

  @override
  void paint(Canvas canvas, Size s) {
    final shader = LinearGradient(colors: colors).createShader(Offset.zero & s);
    if (dotted) {
      final paint = Paint()..shader = shader;
      for (var i = 0; i <= 60; i++) {
        canvas.drawCircle(_pt(s, i / 60), 1.3, paint);
      }
      return;
    }
    final path = Path()..moveTo(0, _pt(s, 0).dy);
    for (var i = 1; i <= 80; i++) {
      final o = _pt(s, i / 80);
      path.lineTo(o.dx, o.dy);
    }
    final fill = Path.from(path)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.last.withValues(alpha: .5), colors.last.withValues(alpha: 0)],
        ).createShader(Offset.zero & s),
    );
    canvas.drawPath(path, Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2);
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) => old.colors != colors;
}

class _Bar extends StatelessWidget {
  final double v;
  const _Bar(this.v);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: 8,
        child: Stack(children: [
          Container(color: p.line),
          FractionallySizedBox(
            widthFactor: v.clamp(0.015, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(colors: [p.brand, p.sky, p.mint])),
            ),
          ),
        ]),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<double> values;
  final Color track;
  _DonutPainter(this.values, this.track);

  @override
  void paint(Canvas canvas, Size s) {
    const stroke = 24.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, s.width - stroke, s.height - stroke);
    canvas.drawArc(rect, 0, 2 * math.pi, false, Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke);
    final total = values.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return;
    final gap = values.where((v) => v > 0).length > 1 ? 0.03 : 0.0;
    var start = -math.pi / 2;
    for (final (i, v) in values.indexed) {
      final sweep = v / total * 2 * math.pi;
      if (sweep > gap) {
        canvas.drawArc(rect, start, sweep - gap, false, Paint()
          ..color = segColors[i % segColors.length]
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => true;
}


/// My Balance on the dashboard: total + where it came from.
class _BalanceCard extends StatelessWidget {
  final FundSummary fund;
  final Future<void> Function() onChanged;
  const _BalanceCard({required this.fund, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget part(String label, String value, Color c) => Expanded(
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
    return GlassCard(
      onTap: () => go(context, const MyBalanceScreen()).then((_) => onChanged()),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(tr('My Balance'), style: const TextStyle(fontWeight: FontWeight.w600))),
          TextButton(
            onPressed: () async {
              if (await showFundEntrySheet(context, 'add')) onChanged();
            },
            child: Text(tr('+ Add money')),
          ),
        ]),
        Text(money(fund.balance), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Row(children: [
          part(tr('Money added'), '+ ${money(fund.added - fund.withdrawn)}', p.ok),
          const SizedBox(width: 8),
          part(tr('Commission earned'), '+ ${money(fund.commission)}', p.ok),
          const SizedBox(width: 8),
          part(tr('My installments'), '− ${money(fund.ownPaid)}', p.danger),
        ]),
      ]),
    );
  }
}

/// Who still has to pay, most owed first (one line per customer).
class _DuesKpi extends StatelessWidget {
  final DuesReport dues;
  final Future<void> Function() onOpen;
  const _DuesKpi({required this.dues, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final byMember = <int, (String, double)>{};
    for (final e in dues.items) {
      final cur = byMember[e.memberId];
      byMember[e.memberId] = (nm(e.memberName, e.memberNameTa, e.memberReferredBy), (cur?.$2 ?? 0) + e.due);
    }
    final list = byMember.entries.toList()..sort((a, b) => b.value.$2.compareTo(a.value.$2));
    return GlassCard(
      padding: EdgeInsets.zero,
      onTap: () => go(context, SubPage(title: tr('Reports'), body: const ReportsScreen())).then((_) => onOpen()),
      child: SizedBox(
        height: 182,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('Customer Dues'), style: const TextStyle(fontWeight: FontWeight.w500)),
            const SizedBox(height: 8),
            if (list.isEmpty)
              Text(tr('Everyone has paid'), style: TextStyle(color: p.ok, fontWeight: FontWeight.w700, fontSize: 15))
            else ...[
              for (final e in list.take(3))
                InkWell(
                  onTap: () => go(context, MemberDetailScreen(memberId: e.key)).then((_) => onOpen()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      Expanded(child: Text(e.value.$1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))),
                      Text(money(e.value.$2), style: TextStyle(color: p.danger, fontWeight: FontWeight.w700, fontSize: 12.5)),
                    ]),
                  ),
                ),
              const Spacer(),
              Text(
                '${list.length > 3 ? '+${list.length - 3} · ' : ''}${tr('{n} to pay {a}', {'n': list.length, 'a': money(dues.totalDue)})}',
                style: TextStyle(color: p.muted, fontSize: 11),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../session.dart';
import '../theme.dart';

/// Gradient + soft glows behind every screen (same look as the web body::before).
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: p.bgBase),
      ),
      child: Stack(children: [
        for (final (align, color) in p.glows)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(center: align, radius: 1.0, colors: [color, color.withValues(alpha: 0)]),
              ),
            ),
          ),
        child,
      ]),
    );
  }
}

/// Translucent card with blur and hairline border.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.margin});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = BorderRadius.circular(18);
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Material(
            color: p.surface,
            shape: RoundedRectangleBorder(borderRadius: r, side: BorderSide(color: p.line)),
            child: InkWell(onTap: onTap, borderRadius: r, child: Padding(padding: padding, child: child)),
          ),
        ),
      ),
    );
  }
}

enum Tone { normal, good, warn }

class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Tone tone;
  final IconData? icon;
  const StatTile({super.key, required this.label, required this.value, this.tone = Tone.normal, this.icon});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = switch (tone) { Tone.good => p.ok, Tone.warn => p.danger, Tone.normal => p.ink };
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (icon != null) ...[Icon(icon, size: 16, color: p.muted), const SizedBox(width: 6)],
          Expanded(
            child: Text(label, style: TextStyle(color: p.ink2, fontSize: 13, fontWeight: FontWeight.w500)),
          ),
        ]),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
        ),
      ]),
    );
  }
}

/// Two stat tiles per row.
class StatGrid extends StatelessWidget {
  final List<Widget> children;
  const StatGrid({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(child: children[i]),
          const SizedBox(width: 10),
          Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
        ]),
      ));
    }
    return Column(children: rows);
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final Color bg;
  const Pill(this.text, {super.key, required this.color, required this.bg});

  factory Pill.status(BuildContext c, String status) {
    final p = c.pal;
    return status == 'active'
        ? Pill(tr(status), color: p.ok, bg: p.okSoft)
        : Pill(tr(status), color: p.muted, bg: p.line);
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: color.withValues(alpha: .35)),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w600)),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 14, 2, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
          if (trailing != null) trailing!,
        ]),
      );
}

class EmptyBox extends StatelessWidget {
  final String text;
  const EmptyBox(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: p.brandSoft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.brand.withValues(alpha: .3)),
          ),
          child: Icon(Icons.inbox_outlined, color: p.brand, size: 22),
        ),
        const SizedBox(height: 10),
        Text(text, style: TextStyle(color: p.muted), textAlign: TextAlign.center),
      ]),
    );
  }
}

/// Label above value, used in detail screens.
class KV extends StatelessWidget {
  final String label;
  final Widget value;
  const KV(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label.toUpperCase(),
            style: TextStyle(color: context.pal.muted, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: .8)),
        const SizedBox(height: 4),
        DefaultTextStyle.merge(style: const TextStyle(fontWeight: FontWeight.w600), child: value),
      ]);
}

/// Loads data with a spinner, error + retry, and pull-to-refresh.
class AsyncBody<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext, T data, Future<void> Function() reload) builder;
  const AsyncBody({super.key, required this.load, required this.builder});

  @override
  State<AsyncBody<T>> createState() => AsyncBodyState<T>();
}

class AsyncBodyState<T> extends State<AsyncBody<T>> {
  T? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void didUpdateWidget(covariant AsyncBody<T> old) {
    super.didUpdateWidget(old);
    if (old.load != widget.load) reload();
  }

  Future<void> reload() async {
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    try {
      final d = await widget.load();
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null && _data == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_off, size: 40, color: context.pal.danger),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton(onPressed: reload, child: Text(tr('Retry'))),
          ]),
        ),
      );
    }
    return RefreshIndicator(onRefresh: reload, child: widget.builder(context, _data as T, reload));
  }
}

/// Scrollable page body with standard padding (and room above the bottom nav).
class PageList extends StatelessWidget {
  final List<Widget> children;
  const PageList({super.key, required this.children});

  @override
  Widget build(BuildContext context) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: children,
      );
}

/// Theme + logout icons, same as the web top bar.
class TopActions extends StatelessWidget {
  const TopActions({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      const LangButton(),
      const SizedBox(width: 8),
      _RoundIcon(
        icon: dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        tooltip: dark ? tr('Switch to light mode') : tr('Switch to dark mode'),
        onTap: () => themeController.toggle(Theme.of(context).brightness),
      ),
      const SizedBox(width: 8),
      _RoundIcon(
        icon: Icons.logout,
        tooltip: tr('Logout'),
        danger: true,
        onTap: () async {
          if (await confirmDialog(context, tr('Logout?'), confirmText: tr('Logout'))) session.logout();
        },
      ),
      const SizedBox(width: 12),
    ]);
  }
}

/// Round English ⇄ Tamil switch. Shows the language you'll switch TO: "அ" in English mode, "A" in Tamil.
class LangButton extends StatelessWidget {
  const LangButton({super.key});

  @override
  Widget build(BuildContext context) => _RoundIcon(
        icon: Icons.translate,
        label: isTamil ? 'A' : 'அ',
        tooltip: isTamil ? tr('Switch to English') : tr('Switch to Tamil'),
        onTap: langController.toggle,
      );
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final String? label; // text instead of the icon
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;
  const _RoundIcon({required this.icon, required this.tooltip, required this.onTap, this.danger = false, this.label});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: p.surface,
        shape: CircleBorder(side: BorderSide(color: p.line.withValues(alpha: p.line.a * 1.8))),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: label != null
                ? Center(
                    child: Text(label!,
                        style: TextStyle(color: p.ink, fontSize: 17, fontWeight: FontWeight.w700, height: 1.1)),
                  )
                : Icon(icon, size: 19, color: danger ? p.ink2 : p.ink),
          ),
        ),
      ),
    );
  }
}

/// Member photo (fetched with the auth header) or first-letter avatar.
class MemberAvatar extends StatefulWidget {
  final int memberId;
  final String name;
  final String? photo;
  final double size;
  const MemberAvatar({super.key, required this.memberId, required this.name, this.photo, this.size = 36});

  @override
  State<MemberAvatar> createState() => _MemberAvatarState();
}

final _photoCache = <String, Uint8List>{};

class _MemberAvatarState extends State<MemberAvatar> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MemberAvatar old) {
    super.didUpdateWidget(old);
    if (old.photo != widget.photo) _load();
  }

  Future<void> _load() async {
    final f = widget.photo;
    if (f == null) return setState(() => _bytes = null);
    if (_photoCache[f] != null) return setState(() => _bytes = _photoCache[f]);
    try {
      final (b, _) = await api.getBytes('/members/${widget.memberId}/files/photo');
      _photoCache[f] = b;
      if (mounted) setState(() => _bytes = b);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: widget.size,
      height: widget.size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.brandSoft,
        border: Border.all(color: p.brand.withValues(alpha: .3)),
      ),
      alignment: Alignment.center,
      child: _bytes != null
          ? Image.memory(_bytes!, fit: BoxFit.cover, width: widget.size, height: widget.size)
          : Text(widget.name.isEmpty ? '?' : widget.name[0].toUpperCase(),
              style: TextStyle(color: p.accentInk, fontWeight: FontWeight.w700, fontSize: widget.size * .4)),
    );
  }
}

// ---------- helpers ----------

Future<bool> confirmDialog(BuildContext context, String message, {String? confirmText, bool danger = false}) async {
  final p = context.pal;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: p.danger) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirmText ?? tr('OK')),
        ),
      ],
    ),
  );
  return ok ?? false;
}

void toast(BuildContext context, String msg, {bool error = false}) {
  final p = context.pal;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? p.danger : null,
    ));
}

Future<String?> pickDate(BuildContext context, String initialIso, {String? lastIso}) async {
  final d = await showDatePicker(
    context: context,
    initialDate: parseDate(initialIso),
    firstDate: DateTime(2000),
    lastDate: lastIso != null ? parseDate(lastIso) : DateTime(2100),
  );
  return d == null ? null : isoDate(d);
}

Future<void> callPhone(String phone) => launchUrl(Uri.parse('tel:$phone'));

Future<T?> go<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// Screen pushed on top of the tabs: gradient background + app bar.
class SubPage extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  final Widget body;
  final Widget? fab;
  const SubPage({super.key, required this.title, required this.body, this.actions, this.fab});

  @override
  Widget build(BuildContext context) => AppBackground(
        child: Scaffold(
          appBar: AppBar(title: Text(title, overflow: TextOverflow.ellipsis), actions: actions),
          body: body,
          floatingActionButton: fab,
        ),
      );
}

/// Tappable date field.
class DateField extends StatelessWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final String? lastIso;
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.lastIso});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () async {
          final v = await pickDate(context, value, lastIso: lastIso);
          if (v != null) onChanged(v);
        },
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.calendar_today, size: 18)),
          child: Text(fmtDate(value)),
        ),
      );
}

/// Inline error / success banner.
class Banner2 extends StatelessWidget {
  final String text;
  final bool ok;
  const Banner2(this.text, {super.key, this.ok = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = ok ? p.ok : p.danger;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ok ? p.okSoft : p.dangerSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: .35)),
      ),
      child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w500)),
    );
  }
}

/// Title + subtitle + trailing amount row used for payments and tickets.
class InfoRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const InfoRow({super.key, this.leading, required this.title, this.subtitle, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: TextStyle(color: p.muted, fontSize: 12.5)),
              ],
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ]),
      ),
    );
  }
}

/// Rows separated by hairlines.
class Rows extends StatelessWidget {
  final List<Widget> children;
  const Rows({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final out = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) out.add(Divider(height: 1, color: context.pal.line));
      out.add(children[i]);
    }
    return Column(children: out);
  }
}

/// "This month (M2): paid ₹5,500 · balance ₹14,500" with a small progress bar.
/// Members pay the month's installment in parts; this shows how far they've got.
class MonthProgress extends StatelessWidget {
  final int month;
  final double paid;
  final double balance;
  const MonthProgress({super.key, required this.month, required this.paid, required this.balance});

  @override
  Widget build(BuildContext context) {
    if (month <= 0) return const SizedBox.shrink();
    final p = context.pal;
    final total = paid + balance;
    final done = balance <= 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        tr('This month (M{m}): paid {a} · balance {b}', {'m': month, 'a': money(paid), 'b': money(balance)}),
        style: TextStyle(color: done ? p.ok : p.warn, fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 5),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: total > 0 ? paid / total : 0,
          minHeight: 6,
          backgroundColor: p.line,
          color: done ? p.ok : p.warn,
        ),
      ),
    ]);
  }
}

/// Plan notice at the top of the app: trial ending, payment due, or read-only.
class PlanBanner extends StatelessWidget {
  const PlanBanner({super.key});

  static const _warnDays = 7;

  @override
  Widget build(BuildContext context) {
    final s = session.subscription;
    if (s == null) return const SizedBox.shrink();
    final p = context.pal;
    final status = s['status'] as String? ?? '';
    final daysLeft = (s['days_left'] as num?)?.toInt() ?? 0;
    final graceDays = (s['grace_days'] as num?)?.toInt() ?? 0;
    final date = fmtDate('${s['valid_until']}');

    String? text;
    var c = p.warn;
    var bg = p.warnSoft;
    if (status == 'expired' || status == 'suspended') {
      text = tr('Subscription expired. You can view your data, but adding or changing anything is locked. Please renew.');
      c = p.danger;
      bg = p.dangerSoft;
    } else if (status == 'grace') {
      text = tr('Your plan ended on {date}. The app becomes read-only in {n} days. Please renew.',
          {'date': date, 'n': graceDays + daysLeft});
    } else if (daysLeft <= _warnDays) {
      text = tr(status == 'trial' ? 'Free trial ends in {n} days ({date}).' : 'Your plan ends in {n} days ({date}).',
          {'n': daysLeft, 'date': date});
      if (status == 'trial') {
        c = p.accentInk;
        bg = p.brandSoft;
      }
    }
    if (text == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: .35)),
      ),
      child: Row(children: [
        Icon(Icons.info_outline, size: 18, color: c),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w500))),
      ]),
    );
  }
}

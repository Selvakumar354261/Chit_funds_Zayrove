import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../i18n.dart';
import 'common.dart';
import 'member_form.dart';

/// Search an existing member or register a new one; calls onPick when the user confirms.
/// onPick returns false to keep the selection (e.g. when adding failed).
class MemberPicker extends StatefulWidget {
  final Future<bool> Function(Member) onPick;
  final List<int> markIds;
  final String buttonLabel;
  final bool busy;
  MemberPicker({
    super.key,
    required this.onPick,
    this.markIds = const [],
    this.buttonLabel = 'Add',
    this.busy = false,
  });

  @override
  State<MemberPicker> createState() => _MemberPickerState();
}

class _MemberPickerState extends State<MemberPicker> {
  final _q = TextEditingController();
  Timer? _debounce;
  List<Member> _results = [];
  Member? _picked;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _search() async {
    try {
      final data = await api.get('/members', {'q': _q.text.trim()});
      if (mounted) setState(() => _results = listOf(data, Member.fromJson));
    } catch (_) {}
  }

  Future<void> _confirm() async {
    if (_picked == null || widget.busy) return;
    if (await widget.onPick(_picked!)) {
      setState(() => _picked = null);
      _q.clear();
      _search();
    }
  }

  Future<void> _create() async {
    final m = await Navigator.of(context).push<Member>(MaterialPageRoute(builder: (_) => const MemberFormPage()));
    if (m == null) return;
    _search();
    // keep the new member selected if adding them failed, so a retry is one tap
    if (!await widget.onPick(m) && mounted) setState(() => _picked = m);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _q,
        decoration: InputDecoration(hintText: tr('Search name, phone or ID'), prefixIcon: Icon(Icons.search)),
        onChanged: (_) {
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 250), _search);
        },
      ),
      const SizedBox(height: 10),
      Container(
        constraints: const BoxConstraints(maxHeight: 280),
        decoration: BoxDecoration(border: Border.all(color: p.line), borderRadius: BorderRadius.circular(12)),
        child: _results.isEmpty
            ? Padding(padding: const EdgeInsets.all(14), child: Text(tr('No members found'), style: TextStyle(color: p.muted)))
            : ListView.separated(
                shrinkWrap: true,
                itemCount: _results.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: p.line),
                itemBuilder: (_, i) {
                  final m = _results[i];
                  final on = _picked?.id == m.id;
                  return ListTile(
                    dense: true,
                    selected: on,
                    selectedTileColor: p.brandSoft,
                    leading: MemberAvatar(memberId: m.id, name: nm(m.name, m.nameTa), photo: m.photoFile, size: 34),
                    title: Text(nm(m.name, m.nameTa, m.referredBy), style: TextStyle(fontWeight: FontWeight.w600, color: p.ink)),
                    subtitle: Text('${m.memberCode ?? ''} · ${m.phone}', style: TextStyle(color: p.muted)),
                    trailing: widget.markIds.contains(m.id) ? Pill(tr('added'), color: p.ok, bg: p.okSoft) : null,
                    onTap: () => setState(() => _picked = m),
                  );
                },
              ),
      ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _picked == null || widget.busy ? null : _confirm,
        child: Text(widget.busy ? tr('Adding…') : widget.buttonLabel),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: widget.busy ? null : _create,
        icon: const Icon(Icons.person_add_alt, size: 18),
        label: Text(tr('Register new member')),
      ),
    ]);
  }
}

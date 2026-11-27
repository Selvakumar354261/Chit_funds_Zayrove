import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../i18n.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/member_form.dart';
import 'member_detail.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final _q = TextEditingController();
  Timer? _debounce;
  final _body = GlobalKey<AsyncBodyState<List<Member>>>();

  Future<List<Member>> _load() async => listOf(await api.get('/members', {'q': _q.text.trim()}), Member.fromJson);

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        heroTag: 'newMember',
        tooltip: tr('New member'),
        onPressed: () async {
          final m = await go<Member>(context, const MemberFormPage());
          if (m != null) _body.currentState?.reload();
        },
        child: const Icon(Icons.person_add_alt, size: 26),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _q,
            decoration: InputDecoration(
              hintText: tr('Search name, phone, ID or document no'),
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 250), () => _body.currentState?.reload());
            },
          ),
        ),
        Expanded(
          child: AsyncBody<List<Member>>(
            key: _body,
            load: _load,
            builder: (context, members, reload) => PageList(children: [
              Text(tr('{n} members', {'n': members.length}), style: TextStyle(color: p.muted)),
              const SizedBox(height: 10),
              GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                child: members.isEmpty
                    ? EmptyBox(tr('No members found'))
                    : Rows(children: [
                        for (final m in members)
                          InfoRow(
                            onTap: () async {
                              await go(context, MemberDetailScreen(memberId: m.id));
                              reload();
                            },
                            leading: MemberAvatar(memberId: m.id, name: nm(m.name, m.nameTa), photo: m.photoFile, size: 40),
                            title: nm(m.name, m.nameTa, m.referredBy),
                            subtitle: '${m.memberCode ?? ''} · ${m.phone}\n'
                                '${m.idDocType != null ? docName(m.idDocType) : tr('Document missing')}'
                                ' · ${tr('{n} ticket(s)', {'n': m.tickets})}',
                            trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Text(m.totalDue > 0 ? money(m.totalDue) : '—',
                                  style: TextStyle(color: m.totalDue > 0 ? p.danger : p.muted, fontWeight: FontWeight.w700)),
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(Icons.call_outlined, size: 19, color: p.brand),
                                  tooltip: tr('Call'),
                                  onPressed: () => callPhone(m.phone),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(Icons.edit_outlined, size: 19, color: p.ink2),
                                  tooltip: tr('Edit'),
                                  onPressed: () async {
                                    await go<Member>(context, MemberFormPage(member: m));
                                    reload();
                                  },
                                ),
                              ]),
                            ]),
                          ),
                      ]),
              ),
              const SizedBox(height: 70),
            ]),
          ),
        ),
      ]),
    );
  }
}

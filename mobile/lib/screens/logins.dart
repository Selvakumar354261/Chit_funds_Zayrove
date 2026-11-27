import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AppUser {
  final int id;
  final String username;
  final String role;
  AppUser.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        username = j['username'],
        role = j['role'];
}

/// Admin screen to manage logins: admins see everything, agents see only customer dues.
class LoginsScreen extends StatefulWidget {
  const LoginsScreen({super.key});

  @override
  State<LoginsScreen> createState() => _LoginsScreenState();
}

class _LoginsScreenState extends State<LoginsScreen> {
  final _body = GlobalKey<AsyncBodyState<List<AppUser>>>();

  Future<List<AppUser>> _load() async => listOf(await api.get('/users'), AppUser.fromJson);

  Future<void> _edit(AppUser? u) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: _LoginForm(user: u),
      ),
    );
    if (saved == true) _body.currentState?.reload();
  }

  Future<void> _delete(AppUser u) async {
    if (!await confirmDialog(context, tr('Delete login "{u}"?', {'u': u.username}), confirmText: tr('Delete'), danger: true)) {
      return;
    }
    try {
      await api.delete('/users/${u.id}');
      _body.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SubPage(
      title: tr('Logins'),
      fab: FloatingActionButton(
        heroTag: 'newLogin',
        tooltip: tr('New login'),
        onPressed: () => _edit(null),
        child: const Icon(Icons.add, size: 28),
      ),
      body: AsyncBody<List<AppUser>>(
        key: _body,
        load: _load,
        builder: (context, users, reload) => PageList(children: [
          Text(tr('Admins see everything · Agents see only how much each customer has to pay'),
              style: TextStyle(color: p.muted, fontSize: 12.5)),
          const SizedBox(height: 10),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Rows(children: [
              for (final u in users)
                InfoRow(
                  onTap: () => _edit(u),
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: p.brandSoft,
                    child: Text(u.username.characters.first.toUpperCase(),
                        style: TextStyle(color: p.accentInk, fontWeight: FontWeight.w700)),
                  ),
                  title: u.username == session.username ? '${u.username} ${tr('(you)')}' : u.username,
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    u.role == 'admin'
                        ? Pill(tr('Admin'), color: p.ok, bg: p.okSoft)
                        : Pill(tr('Agent'), color: p.brand, bg: p.brandSoft),
                    if (u.username != session.username)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.delete_outline, size: 19, color: p.danger),
                        tooltip: tr('Delete'),
                        onPressed: () => _delete(u),
                      ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 70),
        ]),
      ),
    );
  }
}

class _LoginForm extends StatefulWidget {
  final AppUser? user;
  const _LoginForm({this.user});

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  late final _username = TextEditingController(text: widget.user?.username);
  final _password = TextEditingController();
  late String _role = widget.user?.role ?? 'agent';
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final u = widget.user;
    final pw = _password.text;
    if (u == null && (_username.text.trim().length < 3 || pw.length < 6)) {
      setState(() => _error = tr('Username min 3 characters, password min 6'));
      return;
    }
    if (pw.isNotEmpty && pw.length < 6) {
      setState(() => _error = tr('Password must be at least 6 characters'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (u == null) {
        await api.post('/users', {'username': _username.text.trim(), 'password': pw, 'role': _role});
      } else {
        await api.put('/users/${u.id}', {'role': _role, 'password': pw.isEmpty ? null : pw});
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(u == null ? tr('New login') : tr('Edit login · {u}', {'u': u.username}),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
        if (_error != null) Banner2(_error!),
        TextField(
          controller: _username,
          enabled: u == null,
          autocorrect: false,
          decoration: InputDecoration(labelText: tr('Username')),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _role,
          decoration: InputDecoration(labelText: tr('Role')),
          items: [
            DropdownMenuItem(value: 'agent', child: Text(tr('Agent — customer dues only'))),
            DropdownMenuItem(value: 'admin', child: Text(tr('Admin — full access'))),
          ],
          onChanged: (v) => setState(() => _role = v ?? 'agent'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(
            labelText: u == null ? tr('Password') : tr('New password'),
            helperText: u == null ? tr('min 6 characters') : tr('leave empty to keep the current one'),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? tr('Saving…') : tr('Save'))),
      ]),
    );
  }
}

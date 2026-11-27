import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'i18n.dart';

/// Login state + server address, kept on the device.
class Session extends ChangeNotifier {
  static const _kToken = 'chit_token';
  static const _kUser = 'chit_user';
  static const _kServer = 'chit_server';
  static const _kRole = 'chit_role';

  String? username;

  /// 'admin' (full app) or 'agent' (customer dues only). Super admins use the website.
  String? role;

  /// The company this login belongs to (printed on receipts) and its plan status.
  String? companyName;
  String? companyAddress;
  String? companyPhone;

  /// {status: trial|active|grace|expired|suspended, valid_until, days_left, grace_days, read_only}
  Map<String, dynamic>? subscription;
  bool get isAuthed => api.token != null;
  bool get isAgent => role == 'agent';

  /// This app's own server. Set it when building, e.g.
  /// `flutter build apk --dart-define=API_URL=https://YOUR-DOMAIN/api`
  /// (local testing: --dart-define=API_URL=http://localhost:8000/api)
  static const defaultServer = String.fromEnvironment('API_URL');

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    api.baseUrl = defaultServer;
    await p.remove(_kServer); // an address saved by older versions is no longer used
    api.token = p.getString(_kToken);
    username = p.getString(_kUser);
    role = p.getString(_kRole);
    api.onUnauthorized = logout;
    if (api.token != null) {
      try {
        role = (await api.get('/auth/me'))['role'];
        if (role != null) await p.setString(_kRole, role!);
        await refreshCompany();
      } catch (_) {}
    }
  }

  /// Business details for receipts + subscription status for the banner.
  Future<void> refreshCompany() async {
    final c = await api.get('/company');
    companyName = c['name'];
    companyAddress = c['address'];
    companyPhone = c['phone'];
    subscription = (c['subscription'] as Map).cast<String, dynamic>();
    notifyListeners();
  }

  Future<void> login(String user, String password) async {
    final data = await api.post('/auth/login', {'username': user, 'password': password});
    if (data['role'] == 'superadmin') {
      throw ApiError(tr('Super admin: please use the website.'));
    }
    api.token = data['access_token'];
    username = data['username'];
    role = data['role'] ?? 'admin';
    final p = await SharedPreferences.getInstance();
    await p.setString(_kToken, api.token!);
    await p.setString(_kUser, username!);
    await p.setString(_kRole, role!);
    companyName = data['company_name'];
    try {
      await refreshCompany();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> logout() async {
    api.token = null;
    username = null;
    role = null;
    companyName = companyAddress = companyPhone = null;
    subscription = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_kToken);
    await p.remove(_kUser);
    await p.remove(_kRole);
    notifyListeners();
  }
}

final session = Session();

import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'i18n.dart';

/// Error with a readable message pulled out of a FastAPI response.
class ApiError implements Exception {
  final int? status;
  final String message;
  ApiError(this.message, [this.status]);
  @override
  String toString() => message;
}

/// Thin JSON client for the chit fund backend (same API the web app uses).
class Api {
  Api._();
  static final Api instance = Api._();

  /// e.g. http://192.168.1.10:8000/api
  String baseUrl = '';
  String? token;

  /// Called when the server says the session is no longer valid.
  void Function()? onUnauthorized;

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) q[k] = v.toString();
    });
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return Uri.parse('$base$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  Map<String, String> _headers({String? contentType = 'application/json'}) => {
        if (contentType != null) 'Content-Type': contentType,
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> get(String path, [Map<String, dynamic>? query]) =>
      _send(() => http.get(_uri(path, query), headers: _headers()));

  Future<dynamic> post(String path, Object? body) =>
      _send(() => http.post(_uri(path), headers: _headers(), body: jsonEncode(body)));

  Future<dynamic> put(String path, Object? body) =>
      _send(() => http.put(_uri(path), headers: _headers(), body: jsonEncode(body)));

  Future<dynamic> delete(String path) => _send(() => http.delete(_uri(path), headers: _headers()));

  /// Upload a raw file as the request body (the backend reads Content-Type to pick the extension).
  Future<dynamic> putBytes(String path, Uint8List bytes, String contentType) =>
      _send(() => http.put(_uri(path), headers: _headers(contentType: contentType), body: bytes));

  Future<(Uint8List, String)> getBytes(String path) async {
    final res = await _raw(() => http.get(_uri(path), headers: _headers(contentType: null)));
    return (res.bodyBytes, res.headers['content-type'] ?? '');
  }

  Future<dynamic> _send(Future<http.Response> Function() call) async {
    final res = await _raw(call);
    if (res.body.isEmpty) return null;
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  Future<http.Response> _raw(Future<http.Response> Function() call) async {
    if (baseUrl.isEmpty) throw ApiError(tr('Server address is not set'));
    http.Response res;
    try {
      res = await call().timeout(const Duration(seconds: 20));
    } catch (e) {
      throw ApiError(tr('Cannot reach the server. Check the server address and your network.'));
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return res;
    if (res.statusCode == 401 && token != null) onUnauthorized?.call();
    throw ApiError(_detail(res), res.statusCode);
  }

  /// Same rules as the web app's errMsg(): string detail, or first validation error.
  static String _detail(http.Response res) {
    try {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      final d = body is Map ? body['detail'] : null;
      if (d is String) return d;
      if (d is List && d.isNotEmpty && d.first is Map) {
        final first = d.first as Map;
        final msg = (first['msg'] ?? 'invalid').toString().replaceFirst(RegExp(r'^Value error, '), '');
        final loc = first['loc'];
        final field = loc is List && loc.isNotEmpty ? loc.last.toString() : null;
        return field != null && field != 'body' ? '$field: $msg' : msg;
      }
    } catch (_) {}
    return 'Something went wrong (${res.statusCode})';
  }
}

final api = Api.instance;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'config.dart';

class ApiException implements Exception {
  final String message;
  final int status;
  final bool isAuth;
  ApiException(this.message, {this.status = 0, this.isAuth = false});
  @override
  String toString() => message;
}

/// Talks to the PHP backend at /api/v1. Every response is {"ok":true,...} or {"ok":false,"error":"..."}.
class Api {
  Api._();
  static final Api instance = Api._();

  String? token;
  String lang = 'en';

  /// Called when the server says the login has expired.
  void Function()? onAuthExpired;

  Uri _uri(String path) => Uri.parse('${AppConfig.baseUrl}/api/v1/$path');

  Map<String, String> get _headers {
    final h = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-Lang': lang,
    };
    if (AppConfig.restaurantSlug.isNotEmpty) h['X-Restaurant'] = AppConfig.restaurantSlug;
    final t = token;
    if (t != null && t.isNotEmpty) {
      h['Authorization'] = 'Bearer $t';
      h['X-Auth-Token'] = t;
    }
    return h;
  }

  Future<Map<String, dynamic>> get(String path) =>
      _send(() => http.get(_uri(path), headers: _headers));

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) =>
      _send(() => http.post(_uri(path), headers: _headers, body: jsonEncode(body ?? <String, dynamic>{})));

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() call) async {
    http.Response res;
    try {
      res = await call().timeout(const Duration(seconds: 25));
    } on SocketException {
      throw ApiException('No internet connection. Please check your network.');
    } on TimeoutException {
      throw ApiException('Server is taking too long. Please try again.');
    } on http.ClientException {
      throw ApiException('Could not reach the server. Please try again.');
    }
    Map<String, dynamic> j;
    try {
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      j = d is Map<String, dynamic> ? d : <String, dynamic>{};
    } catch (_) {
      throw ApiException('Unexpected server response (${res.statusCode}). Check the website address in config.dart.',
          status: res.statusCode);
    }
    if (j['ok'] == true) return j;
    final auth = j['code'] == 'auth' || res.statusCode == 401;
    if (auth && onAuthExpired != null) onAuthExpired!();
    throw ApiException((j['error'] ?? 'Something went wrong').toString(), status: res.statusCode, isAuth: auth);
  }
}

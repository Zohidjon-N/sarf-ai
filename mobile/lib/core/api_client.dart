import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/expense.dart';
import '../services/account.dart';
import 'budget.dart';
import 'settings.dart';

/// [key] is an i18n key.
class ApiException implements Exception {
  ApiException(this.key);
  final String key;
}

class ApiClient {
  ApiClient(this.settings) : account = AccountService(settings);
  final AppSettings settings;
  final AccountService account;

  Future<dynamic> _send(
    http.BaseRequest Function(Uri Function(String) url) build, {
    bool signingIn = false,
  }) async {
    final client = http.Client();
    try {
      final request = build((path) => Uri.parse('${settings.apiUrl}/api$path'));
      if (settings.token.isNotEmpty) request.headers['X-App-Token'] = settings.token;
      request.headers['X-Device-Id'] = settings.deviceId;
      if (signingIn || settings.email != null) {
        final token = await account.idToken();
        if (token == null) throw ApiException('errSession');
        request.headers['Authorization'] = 'Bearer $token';
      }
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 90));
      if (response.statusCode >= 300) {
        throw ApiException(switch (response.statusCode) {
          401 => response.body.contains('Google') ? 'errSession' : 'errAuth',
          502 => 'errAi',
          _ => 'errServer',
        });
      }
      return response.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(response.bodyBytes));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('errNet');
    } finally {
      client.close();
    }
  }

  http.Request _json(String method, Uri url, [Object? body]) {
    final request = http.Request(method, url);
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return request;
  }

  List<Expense> _list(dynamic data) =>
      (data as List).map((e) => Expense.fromJson(e as Map<String, dynamic>)).toList();

  Future<List<Expense>> parseText(String text) async =>
      _list((await _send((u) => _json('POST', u('/parse-text'), {'text': text})))['expenses']);

  /// [kind] is "voice" or "image".
  Future<List<Expense>> parseFile(String kind, String path) async {
    final file = await http.MultipartFile.fromPath('file', path);
    final data = await _send((u) => http.MultipartRequest('POST', u('/parse-$kind'))..files.add(file));
    return _list(data['expenses']);
  }

  Future<void> create(List<Expense> items) => _send(
    (u) => _json('POST', u('/expenses'), {
      'expenses': [for (final e in items) e.toJson()],
    }),
  );

  Future<void> update(Expense e) => _send((u) => _json('PUT', u('/expenses/${e.id}'), e.toJson(patch: true)));

  Future<void> delete(int id) => _send((u) => _json('DELETE', u('/expenses/$id')));

  Future<List<Expense>> expenses(String month) async =>
      _list(await _send((u) => _json('GET', u('/expenses?month=$month&limit=500'))));

  /// Currency -> {total, count, categories}
  Future<Map<String, dynamic>> stats(String month) async =>
      (await _send((u) => _json('GET', u('/stats/monthly?month=$month'))))['currencies']
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> me() async =>
      await _send((u) => _json('GET', u('/me')), signingIn: true) as Map<String, dynamic>;

  Future<void> deleteAccount() => _send((u) => _json('DELETE', u('/me')));

  /// Moves this device's guest expenses into the signed-in account.
  Future<void> claim() => _send((u) => _json('POST', u('/account/claim')));

  /// Null if this account has never saved limits.
  Future<Budgets?> budgets() async {
    final data = (await _send((u) => _json('GET', u('/budgets'))))['budgets'] as Map<String, dynamic>?;
    return data == null ? null : budgetsFromJson(data);
  }

  Future<void> saveBudgets(Budgets budgets) =>
      _send((u) => _json('PUT', u('/budgets'), {'budgets': budgets}));

  /// {"day": {currency: total}, "year": {currency: total}}
  Future<Map<String, dynamic>> spent(String day, int year) async =>
      await _send((u) => _json('GET', u('/stats/spent?day=$day&year=$year'))) as Map<String, dynamic>;
}

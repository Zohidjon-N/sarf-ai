import 'dart:convert';

import '../core/api_client.dart';
import '../core/budget.dart';

/// Guests keep limits on the phone. Signed-in users keep them on the server, cached per account.
class BudgetStore {
  BudgetStore(this.api);
  final ApiClient api;

  static const _guestKey = 'budgets';
  String get _key => api.settings.email == null ? _guestKey : '$_guestKey:${api.settings.email}';

  Budgets _read(String key) {
    final raw = api.settings.readString(key);
    return raw == null ? {} : budgetsFromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Budgets cached() => _read(_key);

  /// Refreshes from the server when signed in. Throws ApiException if that fails.
  Future<Budgets> load() async {
    if (api.settings.email == null) return cached();
    final key = _key;
    var remote = await api.budgets();
    if (remote == null) {
      // The account has never saved limits: start it with this phone's guest limits.
      remote = _read(_guestKey);
      if (remote.isNotEmpty) await api.saveBudgets(remote);
    }
    await api.settings.writeString(key, jsonEncode(remote));
    return remote;
  }

  /// Replaces the limits of one currency. An empty map clears them.
  Future<void> save(String currency, Map<String, double> limits) async {
    final all = await load();
    if (limits.isEmpty) {
      all.remove(currency);
    } else {
      all[currency] = limits;
    }
    if (api.settings.email != null) await api.saveBudgets(all);
    await api.settings.writeString(_key, jsonEncode(all));
  }
}

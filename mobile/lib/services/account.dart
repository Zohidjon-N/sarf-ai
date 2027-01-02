import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';

import '../core/config.dart';
import '../core/settings.dart';

/// Optional Google Sign-In. ID tokens live about an hour and are kept only in memory.
class AccountService {
  AccountService(this.settings);
  final AppSettings settings;

  static const configured = AppConfig.googleServerClientId != '';

  Future<void>? _init;
  Future<String?>? _refreshing;
  String? _token;

  Future<void> _ensureInit() => _init ??= GoogleSignIn.instance
      .initialize(serverClientId: AppConfig.googleServerClientId)
      .onError<Object>((error, stack) {
        _init = null; // allow another try
        Error.throwWithStackTrace(error, stack);
      });

  /// Interactive sign-in. Call [AppSettings.setAccount] once the server accepts it.
  Future<GoogleSignInAccount> signIn() async {
    await _ensureInit();
    final account = await GoogleSignIn.instance.authenticate();
    _token = account.authentication.idToken;
    return account;
  }

  /// After the server has deleted the account: drop its local cache and Google's app grant.
  Future<void> forgetDeletedAccount() async {
    await settings.remove('budgets:${settings.email}');
    try {
      await _ensureInit();
      await GoogleSignIn.instance.disconnect();
    } catch (_) {} // the server data is already gone
    await signOut();
  }

  Future<void> signOut() async {
    _token = null;
    await settings.setAccount(null, null);
    try {
      await _ensureInit();
      await GoogleSignIn.instance.signOut();
    } catch (_) {} // already signed out locally
  }

  /// A token valid for at least 5 more minutes, or null if the session cannot be renewed.
  Future<String?> idToken() {
    final token = _token;
    if (token != null && _isFresh(token)) return Future.value(token);
    // Parallel requests share one renewal.
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
  }

  Future<String?> _refresh() async {
    try {
      await _ensureInit();
      final account = await GoogleSignIn.instance.attemptLightweightAuthentication();
      // Never switch to a different account silently.
      if (account == null || (settings.email != null && account.email != settings.email)) return null;
      return _token = account.authentication.idToken;
    } catch (_) {
      return null;
    }
  }

  bool _isFresh(String token) {
    try {
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1])));
      final expires = (jsonDecode(payload) as Map<String, dynamic>)['exp'] as int;
      return expires > DateTime.now().millisecondsSinceEpoch ~/ 1000 + 300;
    } catch (_) {
      return false;
    }
  }
}

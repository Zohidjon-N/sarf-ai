import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/api_client.dart';
import '../../core/i18n.dart';

/// The one Google Sign-In flow, used by the welcome screen and by Settings.
/// Returns true if the user ends up signed in.
Future<bool> signInWithGoogle(BuildContext context, ApiClient api, {bool offerMove = true}) async {
  final account = api.account;
  void snack(String key) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(key))));
  }

  try {
    final user = await account.signIn();
    final me = await api.me();
    if (me['auth_enabled'] != true) {
      await account.signOut();
      snack('authDisabled');
      return false;
    }
    await api.settings.setAccount(user.email, user.displayName ?? user.email);
    if (offerMove && context.mounted && await _askMove(context)) await api.claim();
  } on GoogleSignInException catch (_) {
    // Android also reports setup mistakes (wrong SHA-1 or client ID) as "canceled".
    snack('errSignIn');
  } on ApiException catch (e) {
    // If only moving failed, the user stays signed in.
    if (api.settings.email == null) await account.signOut();
    snack(e.key);
  }
  return api.settings.email != null;
}

Future<bool> _askMove(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('moveTitle')),
        content: Text(context.t('moveBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('notNow'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.t('move'))),
        ],
      ),
    ) ??
    false;

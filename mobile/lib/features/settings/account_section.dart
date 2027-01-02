import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/api_client.dart';
import '../../core/i18n.dart';
import '../../core/settings.dart';
import '../../services/account.dart';

class AccountSection extends StatefulWidget {
  const AccountSection({super.key, required this.settings, required this.api});
  final AppSettings settings;
  final ApiClient api;
  @override
  State<AccountSection> createState() => _AccountSectionState();
}

class _AccountSectionState extends State<AccountSection> {
  bool _busy = false;

  void _snack(String key) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(key))));
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    final account = widget.api.account;
    try {
      final user = await account.signIn();
      final me = await widget.api.me();
      if (me['auth_enabled'] != true) {
        await account.signOut();
        _snack('authDisabled');
      } else {
        await widget.settings.setAccount(user.email, user.displayName ?? user.email);
        if (mounted && await _askMove()) await widget.api.claim();
      }
    } on GoogleSignInException catch (_) {
      // Android also reports setup mistakes (wrong SHA-1 or client ID) as "canceled".
      _snack('errSignIn');
    } on ApiException catch (e) {
      // If only moving failed, the user stays signed in.
      if (widget.settings.email == null) await account.signOut();
      _snack(e.key);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _askMove() async =>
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

  Future<void> _signOut() async {
    setState(() => _busy = true);
    await widget.api.account.signOut();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.settings.email;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.t('account'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (email != null) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.account_circle),
            title: Text(widget.settings.name ?? email),
            subtitle: Text(email),
          ),
          OutlinedButton(onPressed: _busy ? null : _signOut, child: Text(context.t('signOut'))),
        ] else ...[
          Text(context.t(AccountService.configured ? 'guestNote' : 'notConfigured')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy || !AccountService.configured ? null : _signIn,
            icon: const Icon(Icons.login),
            label: Text(context.t('google')),
          ),
        ],
      ],
    );
  }
}

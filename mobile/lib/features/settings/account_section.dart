import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/i18n.dart';
import '../../core/settings.dart';
import '../../services/account.dart';
import '../account/sign_in.dart';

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
    await signInWithGoogle(context, widget.api);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(context.t('deleteAccountAsk')),
        content: Text(context.t('deleteAccountWarning')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t('deleteAccount')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.api.deleteAccount();
      await widget.api.account.forgetDeletedAccount();
      _snack('accountDeleted');
    } on ApiException catch (e) {
      _snack(e.key);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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
          TextButton.icon(
            onPressed: _busy ? null : _deleteAccount,
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            icon: const Icon(Icons.delete_forever),
            label: Text(context.t('deleteAccount')),
          ),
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

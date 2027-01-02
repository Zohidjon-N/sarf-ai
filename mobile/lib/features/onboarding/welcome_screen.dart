import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/i18n.dart';
import '../../core/privacy.dart';
import '../../core/settings.dart';
import '../../services/account.dart';
import '../account/sign_in.dart';

/// Shown once, on the first launch. Setting the flag makes the app switch to Home.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.settings});
  final AppSettings settings;
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  late final _api = ApiClient(widget.settings);
  bool _busy = false;

  Future<void> _google() async {
    setState(() => _busy = true);
    // A new install has no guest expenses to move.
    final signedIn = await signInWithGoogle(context, _api, offerMove: false);
    if (signedIn) await widget.settings.markOnboardingSeen();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'uz', label: Text('O‘zbek')),
                      ButtonSegment(value: 'ru', label: Text('Русский')),
                      ButtonSegment(value: 'en', label: Text('English')),
                    ],
                    selected: {widget.settings.language},
                    onSelectionChanged: _busy ? null : (v) => widget.settings.setLanguage(v.first),
                  ),
                  const SizedBox(height: 40),
                  Center(
                    child: Image.asset(
                      'assets/icon/app_icon.png',
                      width: 128,
                      height: 128,
                      errorBuilder: (_, __, ___) =>
                          Icon(Icons.account_balance_wallet, size: 128, color: theme.colorScheme.primary),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text('Sarf AI', textAlign: TextAlign.center, style: theme.textTheme.headlineLarge),
                  const SizedBox(height: 8),
                  Text(context.t('tagline'), textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 40),
                  // Hidden in builds without a client ID, where it could not work.
                  if (AccountService.configured) ...[
                    FilledButton.icon(
                      onPressed: _busy ? null : _google,
                      icon: const Icon(Icons.login),
                      label: Text(context.t('google')),
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextButton(
                    onPressed: _busy ? null : widget.settings.markOnboardingSeen,
                    child: Text(context.t('guest')),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => openPrivacyPolicy(context),
                    child: Text(context.t('privacyPolicy'), style: theme.textTheme.bodySmall),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

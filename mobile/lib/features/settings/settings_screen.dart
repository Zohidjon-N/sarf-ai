import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/i18n.dart';
import '../../core/privacy.dart';
import '../../core/settings.dart';
import '../../services/budget_store.dart';
import '../budget/budget_dialog.dart';
import 'account_section.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings, required this.api});
  final AppSettings settings;
  final ApiClient api;

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: settings, builder: (context, _) => _page(context));

  Widget _page(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('settings'))),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(context.t('language')),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'uz', label: Text('O‘zbek')),
            ButtonSegment(value: 'ru', label: Text('Русский')),
            ButtonSegment(value: 'en', label: Text('English')),
          ],
          selected: {settings.language},
          onSelectionChanged: (v) => settings.setLanguage(v.first),
        ),
        const Divider(height: 48),
        AccountSection(settings: settings, api: api),
        const Divider(height: 48),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.savings_outlined),
          title: Text(context.t('limits')),
          onTap: () => editBudget(context, BudgetStore(api)),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.privacy_tip_outlined),
          title: Text(context.t('privacyPolicy')),
          trailing: const Icon(Icons.open_in_new),
          onTap: () => openPrivacyPolicy(context),
        ),
      ],
    ),
  );
}

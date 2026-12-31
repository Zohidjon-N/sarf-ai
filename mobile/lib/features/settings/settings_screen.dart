import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/i18n.dart';
import '../../core/settings.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.settings, required this.api});
  final AppSettings settings;
  final ApiClient api;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _url = TextEditingController(text: widget.settings.apiUrl);
  late final _token = TextEditingController(text: widget.settings.token);
  bool _testing = false;

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    final uri = Uri.tryParse(_url.text.trim());
    var result = 'badUrl';
    if (uri != null && ['http', 'https'].contains(uri.scheme) && uri.host.isNotEmpty) {
      setState(() => _testing = true);
      await widget.settings.setServer(_url.text, _token.text);
      try {
        await widget.api.stats(DateTime.now().toIso8601String().substring(0, 7));
        result = 'ok';
      } on ApiException catch (e) {
        result = e.key;
      }
    }
    if (!mounted) return;
    setState(() => _testing = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(result))));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
          selected: {widget.settings.language},
          onSelectionChanged: (v) => widget.settings.setLanguage(v.first),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(labelText: context.t('url')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _token,
          obscureText: true,
          decoration: InputDecoration(labelText: context.t('token')),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _testing ? null : _test, child: Text(context.t('test'))),
        const SizedBox(height: 24),
        Text(context.t('privacy'), style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

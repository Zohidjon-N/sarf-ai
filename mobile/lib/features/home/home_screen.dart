import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_client.dart';
import '../../core/budget.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/privacy.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../models/expense.dart';
import '../../services/budget_store.dart';
import '../../services/share_intent.dart';
import '../budget/budget_bar.dart';
import '../budget/budget_dialog.dart';
import '../capture/capture.dart';
import '../confirm/confirm_screen.dart';
import '../confirm/expense_dialog.dart';
import '../settings/settings_screen.dart';
import 'category_chart.dart';
import 'month_picker.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.settings});
  final AppSettings settings;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _api = ApiClient(widget.settings);
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late final _budgetStore = BudgetStore(_api);
  Budgets _budgets = {};
  Map<String, dynamic>? _spent; // today and the shown year
  bool _loaded = false; // stats of the shown month have arrived
  List<Expense> _expenses = [];
  Map<String, dynamic> _stats = {};
  String? _currency, _error;
  String? _category; // filters the recent list
  bool _busy = false; // a user flow is open; shared content waits
  bool _parsing = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
    ShareIntent.listen(_takeShared);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _recoverLostPhoto();
      await _takeShared();
    });
  }

  Future<void> _load() async {
    final request = ++_request; // ignore replies for a month we already left
    final month = _month.toIso8601String().substring(0, 7);
    _loadBudgets(request); // separate, so a failure here never hides the expenses
    try {
      final results = await Future.wait([_api.expenses(month), _api.stats(month)]);
      if (!mounted || request != _request) return;
      setState(() {
        _expenses = results[0] as List<Expense>;
        _stats = results[1] as Map<String, dynamic>;
        _error = null;
        _loaded = true;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _expenses = [];
        _stats = {};
        _error = e.key;
        _loaded = false;
      });
    }
  }

  DateTime get _today => DateTime.now().toUtc().add(const Duration(hours: 5)); // Tashkent

  Future<void> _loadBudgets(int request) async {
    final year = _month.year;
    setState(() {
      _budgets = _budgetStore.cached();
      _spent = null;
    });
    try {
      final budgets = await _budgetStore.load();
      if (!mounted || request != _request) return;
      setState(() => _budgets = budgets);
    } on ApiException catch (_) {} // keep the cached limits
    if (!_budgets.values.any((l) => l.containsKey('daily') || l.containsKey('yearly'))) return;
    try {
      final spent = await _api.spent(_today.toIso8601String().substring(0, 10), year);
      if (mounted && request == _request) setState(() => _spent = spent);
    } on ApiException catch (_) {} // the bar shows a dash
  }

  Future<void> _editBudget([String currency = 'UZS']) => _flow(() async {
    await editBudget(context, _budgetStore, currency);
    if (mounted) await _load();
  });

  Widget _budgetBar(String currency) {
    double? total(String range) =>
        _spent == null ? null : (_spent![range][currency] as num?)?.toDouble() ?? 0;
    return BudgetBar(
      key: ValueKey(currency),
      currency: currency,
      limits: _budgets[currency]!,
      spent: {
        'daily': total('day'),
        'monthly': _loaded ? (_stats[currency]?['total'] as num?)?.toDouble() ?? 0 : null,
        'yearly': total('year'),
      },
      captions: {
        'daily': _today.toIso8601String().substring(0, 10),
        'monthly': MaterialLocalizations.of(context).formatMonthYear(_month),
        'yearly': '${_month.year}',
      },
      onTap: () => _editBudget(currency),
    );
  }

  void _snack(String key) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(key))));

  /// Runs one flow at a time, then picks up anything shared meanwhile.
  Future<void> _flow(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
    if (mounted) await _takeShared();
  }

  Future<void> _takeShared() async {
    if (_busy || !mounted) return;
    final shared = await ShareIntent.take();
    if (shared == null || !mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    await _flow(() async {
      if (shared.imagePath != null) {
        await _image(shared.imagePath!, ask: true);
      } else if (shared.text != null) {
        // Shown first, so the user can remove private details before sending.
        await _text(shared.text!);
      } else if (shared.failed) {
        _snack('badShare');
      }
    });
  }

  Future<void> _text([String initial = '']) async {
    final text = await showTextSheet(context, initial);
    if (text != null && mounted) await _parse(() => _api.parseText(text));
  }

  Future<void> _voice() async {
    final path = await showModalBottomSheet<String>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => const VoiceSheet(),
    );
    if (path != null && mounted) await _upload('voice', path);
  }

  Future<void> _pick(ImageSource source) async {
    try {
      // Downscaling keeps uploads well under the backend's 10 MB limit.
      final photo = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 2400,
        imageQuality: 85,
      );
      if (photo != null && mounted) await _image(photo.path);
    } catch (_) {
      if (mounted) _snack('badShare');
    }
  }

  Future<void> _recoverLostPhoto() async {
    // Android may kill the app while the camera is open.
    final lost = await ImagePicker().retrieveLostData();
    final file = lost.file;
    if (file != null && mounted) await _flow(() => _image(file.path, ask: true));
  }

  Future<void> _image(String path, {bool ask = false}) async {
    if (ask && !await confirmImage(context, path)) {
      await _remove(path);
      return;
    }
    if (mounted) await _upload('image', path);
  }

  Future<void> _upload(String kind, String path) async {
    await _parse(() => _api.parseFile(kind, path));
    await _remove(path); // keep no copies of receipts or recordings
  }

  Future<void> _remove(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException catch (_) {}
  }

  Future<void> _parse(Future<List<Expense>> Function() call) async {
    // Every text, voice, photo and shared submission passes through here.
    if (!widget.settings.aiConsent) {
      if (!await askAiConsent(context)) return;
      await widget.settings.acceptAiConsent();
    }
    while (mounted) {
      setState(() => _parsing = true);
      try {
        final drafts = await call();
        if (!mounted) return;
        setState(() => _parsing = false);
        if (drafts.isEmpty) return _snack('nothing');
        final saved = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => ConfirmScreen(api: _api, drafts: drafts),
          ),
        );
        if (saved == true && mounted) {
          final date = DateTime.tryParse(drafts.first.createdAt?.substring(0, 10) ?? '') ?? DateTime.now();
          setState(() {
            _month = DateTime(date.year, date.month);
            _category = null;
          });
          await _load();
        }
        return;
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() => _parsing = false);
        if (!await _ask(e.key, 'retry')) return;
      }
    }
  }

  Future<bool> _ask(String title, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.t(title)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.t(action))),
          ],
        ),
      ) ??
      false;

  Future<void> _change(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) _snack(e.key);
    }
    await _load();
  }

  Future<void> _edit(Expense e) => _flow(() async {
    final result = await showDialog<Expense>(
      context: context,
      builder: (_) => ExpenseDialog(expense: e),
    );
    if (result != null) await _change(() => _api.update(result));
  });

  Future<void> _delete(Expense e) => _flow(() async {
    if (await _ask('deleteAsk', 'delete')) await _change(() => _api.delete(e.id!));
  });

  Future<void> _openSettings() => _flow(() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(settings: widget.settings, api: _api),
      ),
    );
    await _load();
  });

  void _shift(int months) => _goTo(DateTime(_month.year, _month.month + months));

  Future<void> _pickMonth() => _flow(() async {
    final month = await showMonthPicker(context, _month);
    if (month != null && mounted) _goTo(month);
  });

  void _goTo(DateTime month) {
    setState(() {
      _month = month;
      _expenses = [];
      _stats = {};
      _category = null;
      _loaded = false;
    });
    _load();
  }

  Widget _dashboard() {
    final currencies = _stats.keys.toList()..sort();
    final selected = currencies.contains(_currency)
        ? _currency!
        : (currencies.contains('UZS') || currencies.isEmpty ? 'UZS' : currencies.first);
    final title = Theme.of(context).textTheme.titleMedium;
    // Drop the filter if its category is gone, e.g. after deleting its last expense.
    final categories = (_stats[selected]?['categories'] as List?) ?? const [];
    final filter = categories.any((c) => c['category'] == _category) ? _category : null;
    final visible = filter == null
        ? _expenses
        : _expenses.where((e) => e.category == filter && e.currency == selected).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
              TextButton.icon(
                onPressed: _pickMonth,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_drop_down),
                label: Text(MaterialLocalizations.of(context).formatMonthYear(_month), style: title),
              ),
              IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
            ],
          ),
          if (_error != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_off),
                title: Text(context.t(_error!)),
                trailing: TextButton(onPressed: _load, child: Text(context.t('retry'))),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(context.t('total')),
                  if (currencies.isEmpty)
                    Text(money(0, 'UZS'), style: Theme.of(context).textTheme.headlineMedium),
                  for (final c in currencies)
                    Text(
                      money(_stats[c]['total'] as num, c),
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  for (final c in _budgets.keys) _budgetBar(c),
                  if (_budgets.isEmpty)
                    TextButton.icon(
                      onPressed: _editBudget,
                      icon: const Icon(Icons.savings_outlined),
                      label: Text(context.t('setLimit')),
                    ),
                ],
              ),
            ),
          ),
          if (currencies.length > 1)
            Wrap(
              spacing: 8,
              children: [
                for (final c in currencies)
                  ChoiceChip(
                    label: Text(c),
                    selected: c == selected,
                    onSelected: (_) => setState(() {
                      _currency = c;
                      _category = null;
                    }),
                  ),
              ],
            ),
          if (_stats[selected] != null)
            CategoryChart(
              categories: categories,
              currency: selected,
              selected: filter,
              onTap: (c) => setState(() => _category = c == filter ? null : c),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(context.t('recent'), style: title),
          ),
          if (filter != null)
            Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                label: Text(context.t('cat.$filter')),
                onDeleted: () => setState(() => _category = null),
              ),
            ),
          if (_expenses.isEmpty && _error == null) Center(child: Text(context.t('empty'))),
          for (final e in visible)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(backgroundColor: categoryColors[e.category], radius: 8),
              title: Text(money(e.amount, e.currency)),
              subtitle: Text(
                '${context.t('cat.${e.category}')} · ${e.createdAt?.substring(0, 10) ?? ''}\n${e.note}',
              ),
              isThreeLine: true,
              onTap: () => _edit(e),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: context.t('delete'),
                onPressed: () => _delete(e),
              ),
            ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String key, VoidCallback onTap) => Expanded(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon), Text(context.t(key))]),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Scaffold(
        appBar: AppBar(
          title: const Text('Sarf AI'),
          actions: [
            IconButton(
              onPressed: _openSettings,
              icon: const Icon(Icons.settings),
              tooltip: context.t('settings'),
            ),
          ],
        ),
        body: _dashboard(),
        bottomNavigationBar: Material(
          elevation: 3,
          child: SafeArea(
            child: Row(
              children: [
                _action(Icons.edit_note, 'text', () => _flow(_text)),
                _action(Icons.photo_camera, 'camera', () => _flow(() => _pick(ImageSource.camera))),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: FloatingActionButton(
                    onPressed: () => _flow(_voice),
                    tooltip: context.t('voice'),
                    child: const Icon(Icons.mic),
                  ),
                ),
                _action(Icons.photo_library, 'gallery', () => _flow(() => _pick(ImageSource.gallery))),
              ],
            ),
          ),
        ),
      ),
      if (_parsing) ...[
        const ModalBarrier(dismissible: false, color: Colors.black54),
        Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(context.t('parsing')),
                ],
              ),
            ),
          ),
        ),
      ],
    ],
  );
}

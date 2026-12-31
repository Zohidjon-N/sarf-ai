import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class I18n {
  I18n(this._strings);
  final Map<String, dynamic> _strings;
  String call(String key) => _strings[key] as String? ?? key;
}

class I18nDelegate extends LocalizationsDelegate<I18n> {
  const I18nDelegate();

  @override
  bool isSupported(Locale locale) => ['uz', 'ru', 'en'].contains(locale.languageCode);

  @override
  Future<I18n> load(Locale locale) async => I18n(
    jsonDecode(await rootBundle.loadString('assets/i18n/${locale.languageCode}.json'))
        as Map<String, dynamic>,
  );

  @override
  bool shouldReload(I18nDelegate old) => false;
}

extension Translate on BuildContext {
  String t(String key) => Localizations.of<I18n>(this, I18n)!(key);
}

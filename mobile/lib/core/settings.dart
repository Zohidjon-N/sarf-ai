import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs);
  final SharedPreferences _prefs;

  static Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    // Only a brand-new install sees the welcome screen, not someone updating the app.
    if (!prefs.containsKey('onboarding_seen')) {
      await prefs.setBool('onboarding_seen', prefs.getKeys().isNotEmpty);
    }
    if (prefs.getString('deviceId') == null) {
      // Random ID that keeps this install's guest expenses separate from others.
      final random = Random.secure();
      final id = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      await prefs.setString('deviceId', id);
    }
    return AppSettings._(prefs);
  }

  String get deviceId => _prefs.getString('deviceId')!;
  String? get email => _prefs.getString('email'); // null while signed out
  String? get name => _prefs.getString('name');
  bool get aiConsent => _prefs.getBool('aiConsent') ?? false;

  bool get onboardingSeen => _prefs.getBool('onboarding_seen') ?? false;

  Future<void> markOnboardingSeen() async {
    await _prefs.setBool('onboarding_seen', true);
    notifyListeners();
  }

  Future<void> remove(String key) => _prefs.remove(key);
  String? readString(String key) => _prefs.getString(key);
  Future<void> writeString(String key, String value) => _prefs.setString(key, value);

  Future<void> acceptAiConsent() => _prefs.setBool('aiConsent', true);

  Future<void> setAccount(String? email, String? name) async {
    if (email == null) {
      await _prefs.remove('email');
      await _prefs.remove('name');
    } else {
      await _prefs.setString('email', email);
      await _prefs.setString('name', name ?? email);
    }
    notifyListeners();
  }

  String get language => _prefs.getString('language') ?? 'uz';
  // Works on a USB phone or emulator after: adb reverse tcp:8000 tcp:8000
  String get apiUrl => _prefs.getString('apiUrl') ?? 'https://nojdihoz-sarf-ai.hf.space';
  String get token => _prefs.getString('token') ?? 'Zohidjon27@uzcoer';

  Future<void> setLanguage(String value) async {
    await _prefs.setString('language', value);
    notifyListeners();
  }

  Future<void> setServer(String url, String token) async {
    await _prefs.setString('apiUrl', url.trim().replaceAll(RegExp(r'/+$'), ''));
    await _prefs.setString('token', token.trim());
    notifyListeners();
  }
}

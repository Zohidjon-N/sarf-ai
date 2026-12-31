import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs);
  final SharedPreferences _prefs;

  static Future<AppSettings> load() async => AppSettings._(await SharedPreferences.getInstance());

  String get language => _prefs.getString('language') ?? 'uz';
  // Works on a USB phone or emulator after: adb reverse tcp:8000 tcp:8000
  String get apiUrl => _prefs.getString('apiUrl') ?? 'http://127.0.0.1:8000';
  String get token => _prefs.getString('token') ?? '';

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

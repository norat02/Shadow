import 'package:flutter/material.dart';

import '../crypto/keystore_service.dart';

/// Stores the selected app theme (light or dark).
class ThemeController extends ChangeNotifier {
  ThemeController({KeystoreService? keystore}) : _keystore = keystore;

  static const _key = 'theme_mode';
  final KeystoreService? _keystore;
  ThemeMode _mode = ThemeMode.dark;

  ThemeMode get mode => _mode;
  bool get isDark => _mode == ThemeMode.dark;

  Future<void> load() async {
    final saved = await _keystore?.read(_key);
    if (saved == 'light' || saved == 'dark') {
      _mode = saved == 'light' ? ThemeMode.light : ThemeMode.dark;
      notifyListeners();
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    await _keystore?.write(_key, mode.name);
  }

  Future<void> toggle() =>
      setMode(isDark ? ThemeMode.light : ThemeMode.dark);
}

import 'package:flutter/material.dart';

import '../core/storage/local_store.dart';

const _kThemeKey = 'omni_theme_mode';

class ThemeController extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  bool get isDark => _mode == ThemeMode.dark;

  void hydrate() {
    final saved = LocalStore.instance.getString(_kThemeKey);
    if (saved == 'dark') {
      _mode = ThemeMode.dark;
    } else if (saved == 'light') {
      _mode = ThemeMode.light;
    } else {
      _mode = ThemeMode.system;
    }
    notifyListeners();
  }

  void toggle() {
    setMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  void setMode(ThemeMode mode) {
    _mode = mode;
    notifyListeners();
    LocalStore.instance.setString(
      _kThemeKey,
      mode == ThemeMode.dark ? 'dark' : (mode == ThemeMode.light ? 'light' : 'system'),
    );
  }
}

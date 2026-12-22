import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/storage/local_store.dart';
import 'mh3nj_themes.dart';

const _kThemeModeKey = 'omni_theme_mode';
const _kActiveThemeKey = 'omni_active_theme_id_v2';
const _kCustomThemesKey = 'omni_custom_themes_v2';

/// Holds the classic light/dark/system mode plus the active mh3nj preset
/// theme and user-created custom themes (ported from web/desktop v3.1).
class ThemeController extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.system;
  String? _activeThemeId;
  List<Mh3njTheme> _customThemes = [];

  ThemeMode get mode => _mode;
  String? get activeThemeId => _activeThemeId;
  List<Mh3njTheme> get customThemes => List.unmodifiable(_customThemes);
  List<Mh3njTheme> get allThemes => [...kMh3njThemes, ..._customThemes];

  Mh3njTheme? get activeTheme {
    final id = _activeThemeId;
    if (id == null) return null;
    for (final t in allThemes) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Effective darkness for icon states and toggles.
  bool get isDark {
    final t = activeTheme;
    if (t != null) return t.isDark;
    if (_mode == ThemeMode.dark) return true;
    if (_mode == ThemeMode.light) return false;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
  }

  void hydrate() {
    final savedMode = LocalStore.instance.getString(_kThemeModeKey);
    if (savedMode == 'dark') {
      _mode = ThemeMode.dark;
    } else if (savedMode == 'light') {
      _mode = ThemeMode.light;
    } else {
      _mode = ThemeMode.system;
    }

    final customRaw = LocalStore.instance.getString(_kCustomThemesKey);
    _customThemes = [];
    if (customRaw != null && customRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(customRaw);
        if (decoded is List) {
          _customThemes = decoded
              .whereType<Map>()
              .map((m) => Mh3njTheme.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      } catch (_) {
        _customThemes = [];
      }
    }

    final activeId = LocalStore.instance.getString(_kActiveThemeKey);
    if (activeId != null && activeId.isNotEmpty && allThemes.any((t) => t.id == activeId)) {
      _activeThemeId = activeId;
    } else {
      _activeThemeId = null;
    }
    notifyListeners();
  }

  void toggle() {
    final t = activeTheme;
    if (t != null) {
      final counterpartId = t.id.endsWith('-dark')
          ? t.id.replaceFirst(RegExp(r'-dark$'), '-light')
          : t.id.endsWith('-light')
              ? t.id.replaceFirst(RegExp(r'-light$'), '-dark')
              : null;
      if (counterpartId != null) {
        for (final candidate in allThemes) {
          if (candidate.id == counterpartId) {
            setTheme(candidate);
            return;
          }
        }
      }
      setMode(t.isDark ? ThemeMode.light : ThemeMode.dark);
      return;
    }
    setMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  /// Selects the classic graphite palette in light/dark/system mode.
  void setMode(ThemeMode mode) {
    _mode = mode;
    _activeThemeId = null;
    LocalStore.instance.remove(_kActiveThemeKey);
    LocalStore.instance.setString(
      _kThemeModeKey,
      mode == ThemeMode.dark ? 'dark' : (mode == ThemeMode.light ? 'light' : 'system'),
    );
    notifyListeners();
  }

  /// Applies a mh3nj preset or custom theme.
  void setTheme(Mh3njTheme theme) {
    _activeThemeId = theme.id;
    LocalStore.instance.setString(_kActiveThemeKey, theme.id);
    LocalStore.instance.setString(_kThemeModeKey, theme.isDark ? 'dark' : 'light');
    notifyListeners();
  }

  Future<void> saveCustomTheme(Mh3njTheme theme) async {
    final id = theme.id.startsWith('custom-') ? theme.id : 'custom-${DateTime.now().millisecondsSinceEpoch}';
    final name = theme.name.startsWith('Custom') ? theme.name : 'Custom ${theme.name}';
    final saved = theme.copyWith(id: id, name: name, custom: true);
    _customThemes = [..._customThemes.where((t) => t.id != id), saved];
    await _persistCustom();
    setTheme(saved);
  }

  Future<void> deleteCustomTheme(String id) async {
    _customThemes = _customThemes.where((t) => t.id != id).toList();
    await _persistCustom();
    if (_activeThemeId == id) {
      _activeThemeId = null;
      await LocalStore.instance.remove(_kActiveThemeKey);
    }
    notifyListeners();
  }

  Future<void> _persistCustom() async {
    await LocalStore.instance.setString(
      _kCustomThemesKey,
      jsonEncode(_customThemes.map((t) => t.toJson()).toList()),
    );
  }
}

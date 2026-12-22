import 'package:flutter/material.dart';

import '../storage/local_store.dart';
import 'translations_ar.dart';
import 'translations_de.dart';
import 'translations_en.dart';
import 'translations_fa.dart';
import 'translations_ja.dart';
import 'translations_ko.dart';
import 'translations_tr.dart';
import 'translations_zh.dart';

/// Supported locales, in the same order the web app exposes them.
const List<Locale> kSupportedLocales = [
  Locale('en'),
  Locale('fa'),
  Locale('de'),
  Locale('tr'),
  Locale('ar'),
  Locale('zh'),
  Locale('ko'),
  Locale('ja'),
];

const Set<String> kRtlLanguageCodes = {'fa', 'ar'};

final Map<String, Map<String, String>> _tables = {
  'en': translationsEN,
  'fa': translationsFA,
  'de': translationsDE,
  'tr': translationsTR,
  'ar': translationsAR,
  'zh': translationsZH,
  'ko': translationsKO,
  'ja': translationsJA,
};

/// A small, dependency-free localization system: a `ChangeNotifier`
/// holding the current locale, with dictionary lookups that fall back
/// to English and then to the raw key so nothing ever renders blank.
///
/// This intentionally avoids the `flutter gen-l10n` / ARB pipeline —
/// that requires a code-generation step tied to the local Flutter SDK
/// version, which can't be executed or verified in this environment.
/// A plain Dart map is simpler, has zero build-step risk, and is easy
/// to extend: add a key to each `translations_xx.dart` file.
class LocaleController extends ChangeNotifier {
  Locale _locale = const Locale('en');

  static const String _persistKey = 'omni_language';

  Locale get locale => _locale;
  bool get isRtl => kRtlLanguageCodes.contains(_locale.languageCode);
  TextDirection get textDirection => isRtl ? TextDirection.rtl : TextDirection.ltr;

  /// Restores the saved language (same key/behavior as the web and
  /// React Native apps, where the locale survives restarts).
  Future<void> hydrate() async {
    await LocalStore.instance.init();
    final saved = LocalStore.instance.getString(_persistKey);
    if (saved != null && kSupportedLocales.any((l) => l.languageCode == saved)) {
      _locale = Locale(saved);
      notifyListeners();
    }
  }

  void setLocale(Locale locale) {
    if (locale.languageCode == _locale.languageCode) return;
    _locale = locale;
    LocalStore.instance.setString(_persistKey, locale.languageCode);
    notifyListeners();
  }

  String translate(String key, [Map<String, String>? args]) {
    final table = _tables[_locale.languageCode] ?? _tables['en']!;
    var value = table[key] ?? _tables['en']![key] ?? key;
    if (args != null) {
      args.forEach((name, replacement) {
        value = value.replaceAll('{{$name}}', replacement);
      });
    }
    return value;
  }
}

extension LocalizationContext on BuildContext {
  LocaleController get localeController =>
      InheritedLocaleController.of(this);

  /// Shorthand: `context.t('nav.home')`
  String t(String key, [Map<String, String>? args]) =>
      localeController.translate(key, args);
}

/// Wires [LocaleController] into the widget tree without pulling in a
/// state-management package just for this — `ListenableBuilder` (built
/// into Flutter) already gives us the rebuild-on-change behavior.
class InheritedLocaleController extends InheritedNotifier<LocaleController> {
  const InheritedLocaleController({
    super.key,
    required LocaleController controller,
    required super.child,
  }) : super(notifier: controller);

  static LocaleController of(BuildContext context) {
    final widget = context.dependOnInheritedWidgetOfExactType<InheritedLocaleController>();
    assert(widget != null, 'No InheritedLocaleController found in context');
    return widget!.notifier!;
  }
}

/// Human-readable language names for the language picker — always
/// shown in their own language (so a user scanning the list recognizes
/// their language by its native form, standard practice for language
/// pickers).
const Map<String, String> kLanguageNativeNames = {
  'en': 'English',
  'fa': 'فارسی',
  'de': 'Deutsch',
  'tr': 'Türkçe',
  'ar': 'العربية',
  'zh': '中文',
  'ko': '한국어',
  'ja': '日本語',
};

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/i18n/app_localizations.dart';
import 'features/shell/app_shell.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

class OmniApp extends StatelessWidget {
  const OmniApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeController()..hydrate()),
        ChangeNotifierProvider(create: (_) => LocaleController()..hydrate()),
      ],
      child: Builder(
        builder: (context) {
          final themeController = context.watch<ThemeController>();
          final localeController = context.watch<LocaleController>();
          final activeTheme = themeController.activeTheme;

          final lightTheme = activeTheme != null ? AppTheme.fromTheme(activeTheme) : AppTheme.light();
          final darkTheme = activeTheme != null ? AppTheme.fromTheme(activeTheme) : AppTheme.dark();

          return InheritedLocaleController(
            controller: localeController,
            child: MaterialApp(
              title: 'Omni',
              debugShowCheckedModeBanner: false,
              theme: lightTheme,
              darkTheme: darkTheme,
              themeMode: activeTheme != null ? ThemeMode.light : themeController.mode,
              locale: localeController.locale,
              supportedLocales: kSupportedLocales,
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              builder: (context, child) {
                // Belt-and-suspenders RTL: also drive Directionality
                // explicitly from our own controller so text direction
                // never depends on locale-resolution edge cases.
                final baseTheme = Theme.of(context);
                return Directionality(
                  textDirection: localeController.textDirection,
                  child: Theme(
                    data: baseTheme.copyWith(
                      textTheme: baseTheme.textTheme.apply(decoration: TextDecoration.none),
                      primaryTextTheme: baseTheme.primaryTextTheme.apply(decoration: TextDecoration.none),
                    ),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(decoration: TextDecoration.none),
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                );
              },
              home: const AppShell(),
            ),
          );
        },
      ),
    );
  }
}

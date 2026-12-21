import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../theme/app_colors.dart';

/// Shown for organs/tools that don't have a fully-built tracker yet.
/// The architecture (theming, i18n, storage, navigation) is all in
/// place — adding a real tracker here means following the same
/// pattern as [GlucoseTrackerScreen] or [WaterTrackerScreen].
class PlaceholderTrackerScreen extends StatelessWidget {
  final String titleKey;
  final IconData icon;
  const PlaceholderTrackerScreen({super.key, required this.titleKey, required this.icon});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t(titleKey))),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(20)),
                child: Icon(icon, size: 30, color: c.textSecondary),
              ),
              const SizedBox(height: 18),
              Text(context.t(titleKey), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 6),
              Text(context.t('common.coming_soon'), style: TextStyle(color: c.textTertiary, fontSize: 13.5)),
            ],
          ),
        ),
      ),
    );
  }
}

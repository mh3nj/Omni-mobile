import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/tools.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import '../trackers/anti_stress_hub_screen.dart';
import '../trackers/barbershop_tracker_screen.dart';
import '../trackers/bone_cracking_screen.dart';
import '../trackers/caffeine_tracker_screen.dart';
import '../trackers/forgetfulness_tracker_screen.dart';
import '../trackers/habit_tracker_screen.dart';
import '../trackers/hair_checker_screen.dart';
import '../trackers/hand_therapy_screen.dart';
import '../trackers/hygiene_tracker_screen.dart';
import '../trackers/growth_tracker_screen.dart';
import '../trackers/placeholder_tracker_screen.dart';
import '../trackers/salt_sugar_tracker_screen.dart';

class LifestyleHubScreen extends StatelessWidget {
  const LifestyleHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rituals = kLifestyleTools.where((t) => t.group == ToolGroup.rituals).toList();
    final mindBody = kLifestyleTools.where((t) => t.group == ToolGroup.mindBody).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          context.t('nav.lifestyle').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.textTertiary),
        ),
        const SizedBox(height: 4),
        Text(context.t('lifestyle.title'), style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text(context.t('lifestyle.subtitle'), style: TextStyle(color: c.textTertiary, fontSize: 13), textAlign: TextAlign.center),
        const SizedBox(height: 22),

        // Hero: daily habits
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HabitTrackerScreen())),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: c.brandGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(16)),
                    child: Icon(Icons.local_fire_department_outlined, color: c.brandInk, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('lifestyle.habits_title'),
                            style: TextStyle(color: c.brandInk, fontWeight: FontWeight.w700, fontSize: 15.5)),
                        const SizedBox(height: 2),
                        Text(context.t('lifestyle.habits_teaser'),
                            style: TextStyle(color: c.brandInk.withOpacity(0.9), fontSize: 12.5)),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: c.brandInk.withOpacity(0.85)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),

        _ToolGroupGrid(title: context.t('lifestyle.daily_rituals'), tools: rituals),
        const SizedBox(height: 22),
        _ToolGroupGrid(title: context.t('lifestyle.mind_and_body'), tools: mindBody),
      ],
    );
  }
}

class _ToolGroupGrid extends StatelessWidget {
  final String title;
  final List<AppTool> tools;
  const _ToolGroupGrid({required this.title, required this.tools});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, constraints) {
          final cols = constraints.maxWidth > 560 ? 4 : 2;
          return GridView.count(
            crossAxisCount: cols,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.05,
            children: [
              for (final tool in tools)
                OmniCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => switch (tool.id) {
                        'caffeine' => const CaffeineTrackerScreen(),
                        'saltsugar' => const SaltSugarTrackerScreen(),
                        'hygiene' => const HygieneTrackerScreen(),
                        'barber' => const BarbershopTrackerScreen(),
                        'memory' => const ForgetfulnessTrackerScreen(),
                        'stress' => const AntiStressHubScreen(),
                        'hands' => const HandTherapyScreen(),
                        'hair' => const HairCheckerScreen(),
                        'bones' => const BoneCrackingScreen(),
                        'growth' => const GrowthTrackerScreen(),
                        _ => PlaceholderTrackerScreen(titleKey: tool.labelKey, icon: tool.icon),
                      },
                    ),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
                        child: Icon(tool.icon, size: 18, color: c.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.t(tool.labelKey),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textPrimary),
                      ),
                    ],
                  ),
                ),
            ],
          );
        }),
      ],
    );
  }
}

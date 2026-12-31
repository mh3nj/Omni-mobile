import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/tools.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import '../../widgets/tracker_page.dart';
import '../trackers/anti_stress_hub_screen.dart';
import '../trackers/barbershop_tracker_screen.dart';
import '../trackers/bone_cracking_screen.dart';
import '../trackers/caffeine_tracker_screen.dart';
import '../trackers/forgetfulness_tracker_screen.dart';
import '../trackers/growth_tracker_screen.dart';
import '../trackers/habit_tracker_screen.dart';
import '../trackers/hair_checker_screen.dart';
import '../trackers/hand_therapy_screen.dart';
import '../trackers/hygiene_tracker_screen.dart';
import '../trackers/placeholder_tracker_screen.dart';
import '../trackers/salt_sugar_tracker_screen.dart';

class LifestyleHubScreen extends StatelessWidget {
  const LifestyleHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rituals = kLifestyleTools.where((t) => t.group == ToolGroup.rituals).toList();
    final mindBody = kLifestyleTools.where((t) => t.group == ToolGroup.mindBody).toList();
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          context.t('nav.lifestyle').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: c.textTertiary),
        ),
        const SizedBox(height: 4),
        Text(
          context.t('lifestyle.title'),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(context.t('lifestyle.subtitle'), style: TextStyle(color: c.textTertiary, fontSize: 13), textAlign: TextAlign.center),
        const SizedBox(height: 22),

        // Hero: daily habits
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => trackerPage(context, const HabitTrackerScreen()))),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [c.brand, c.brandHover], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: c.brand.withValues(alpha: 0.38),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(16)),
                    child: Icon(Icons.local_fire_department_rounded, color: c.brandInk, size: 26),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t('lifestyle.habits_title'),
                          style: TextStyle(color: c.brandInk, fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          context.t('lifestyle.habits_teaser'),
                          style: TextStyle(color: c.brandInk.withValues(alpha: 0.9), fontSize: 12.5, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                    color: c.brandInk.withValues(alpha: 0.85),
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),

        _ToolGroupGrid(title: context.t('lifestyle.daily_rituals'), tools: rituals),
        const SizedBox(height: 24),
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
        Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: c.textPrimary, letterSpacing: -0.2)),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, constraints) {
          final cols = constraints.maxWidth > 560 ? 4 : 2;
          return GridView.count(
            crossAxisCount: cols,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.1,
            children: [
              for (final tool in tools)
                OmniCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => switch (tool.id) {
                        'caffeine' => trackerPage(context, const CaffeineTrackerScreen()),
                        'saltsugar' => trackerPage(context, const SaltSugarTrackerScreen()),
                        'hygiene' => trackerPage(context, const HygieneTrackerScreen()),
                        'barber' => trackerPage(context, const BarbershopTrackerScreen()),
                        'memory' => trackerPage(context, const ForgetfulnessTrackerScreen()),
                        'stress' => trackerPage(context, const AntiStressHubScreen()),
                        'hands' => trackerPage(context, const HandTherapyScreen()),
                        'hair' => trackerPage(context, const HairCheckerScreen()),
                        'bones' => trackerPage(context, const BoneCrackingScreen()),
                        'growth' => trackerPage(context, const GrowthTrackerScreen()),
                        _ => PlaceholderTrackerScreen(titleKey: tool.labelKey, icon: tool.icon),
                      },
                    ),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(14)),
                        child: Icon(tool.icon, size: 20, color: c.brand),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        context.t(tool.labelKey),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary),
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

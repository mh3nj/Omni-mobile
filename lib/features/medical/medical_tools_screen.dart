import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/tools.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import '../trackers/cloud_backup_screen.dart';
import '../trackers/doctor_appointments_screen.dart';
import '../trackers/foot_diary_screen.dart';
import '../trackers/insulin_rotator_screen.dart';
import '../trackers/lab_results_screen.dart';
import '../trackers/local_backup_screen.dart';
import '../trackers/pill_tracker_screen.dart';
import '../trackers/placeholder_tracker_screen.dart';

class MedicalToolsScreen extends StatelessWidget {
  const MedicalToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final care = kMedicalTools.where((t) => t.group == ToolGroup.care).toList();
    final monitoring = kMedicalTools.where((t) => t.group == ToolGroup.monitoring).toList();
    final data = kMedicalTools.where((t) => t.group == ToolGroup.data).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          context.t('nav.medical').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.textTertiary),
        ),
        const SizedBox(height: 4),
        Text(context.t('smart_tools.title'), style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text(context.t('smart_tools.subtitle'), style: TextStyle(color: c.textTertiary, fontSize: 13), textAlign: TextAlign.center),
        const SizedBox(height: 22),
        _ToolGroup(title: context.t('smart_tools.group_care'), tools: care),
        const SizedBox(height: 22),
        _ToolGroup(title: context.t('smart_tools.group_monitoring'), tools: monitoring),
        const SizedBox(height: 22),
        _ToolGroup(title: context.t('smart_tools.group_data'), tools: data),
      ],
    );
  }
}

class _ToolGroup extends StatelessWidget {
  final String title;
  final List<AppTool> tools;
  const _ToolGroup({required this.title, required this.tools});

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
                        'pill' => const PillTrackerScreen(),
                        'doctor' => const DoctorAppointmentsScreen(),
                        'labs' => const LabResultsScreen(),
                        'insulin' => const InsulinRotatorScreen(),
                        'foot' => const FootDiaryScreen(),
                        'cloud' => const CloudBackupScreen(),
                        'localbackup' => const LocalBackupScreen(),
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

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/tools.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import '../../widgets/tracker_page.dart';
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
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: c.textTertiary),
        ),
        const SizedBox(height: 4),
        Text(
          context.t('smart_tools.title'),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(context.t('smart_tools.subtitle'), style: TextStyle(color: c.textTertiary, fontSize: 13), textAlign: TextAlign.center),
        const SizedBox(height: 22),
        _ToolGroup(title: context.t('smart_tools.group_care'), tools: care),
        const SizedBox(height: 24),
        _ToolGroup(title: context.t('smart_tools.group_monitoring'), tools: monitoring),
        const SizedBox(height: 24),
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
                        'pill' => trackerPage(context, const PillTrackerScreen()),
                        'doctor' => trackerPage(context, const DoctorAppointmentsScreen()),
                        'labs' => trackerPage(context, const LabResultsScreen()),
                        'insulin' => trackerPage(context, const InsulinRotatorScreen()),
                        'foot' => trackerPage(context, const FootDiaryScreen()),
                        'cloud' => trackerPage(context, const CloudBackupScreen()),
                        'localbackup' => trackerPage(context, const LocalBackupScreen()),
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

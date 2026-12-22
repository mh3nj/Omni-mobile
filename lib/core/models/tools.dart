import 'package:flutter/material.dart';

enum ToolGroup { rituals, mindBody, care, monitoring, data, extra }

class AppTool {
  final String id;
  final String labelKey;
  final IconData icon;
  final ToolGroup group;

  const AppTool({
    required this.id,
    required this.labelKey,
    required this.icon,
    required this.group,
  });
}

/// Reclassified out of the old flat "Smart Tools" grab-bag and into
/// their own Lifestyle & Habits home — the same fix applied on web.
const List<AppTool> kLifestyleTools = [
  AppTool(id: 'caffeine', labelKey: 'smart_tools.caffeine_tracker', icon: Icons.local_cafe_outlined, group: ToolGroup.rituals),
  AppTool(id: 'saltsugar', labelKey: 'smart_tools.salt_sugar', icon: Icons.balance_outlined, group: ToolGroup.rituals),
  AppTool(id: 'hygiene', labelKey: 'smart_tools.hygiene', icon: Icons.spa_outlined, group: ToolGroup.rituals),
  AppTool(id: 'barber', labelKey: 'smart_tools.barbershop', icon: Icons.content_cut_outlined, group: ToolGroup.rituals),
  AppTool(id: 'stress', labelKey: 'smart_tools.anti_stress', icon: Icons.self_improvement_outlined, group: ToolGroup.mindBody),
  AppTool(id: 'growth', labelKey: 'smart_tools.growth_tracker', icon: Icons.menu_book_outlined, group: ToolGroup.mindBody),
  AppTool(id: 'memory', labelKey: 'smart_tools.forgetfulness', icon: Icons.psychology_alt_outlined, group: ToolGroup.mindBody),
  AppTool(id: 'hands', labelKey: 'smart_tools.hand_therapy', icon: Icons.back_hand_outlined, group: ToolGroup.mindBody),
  AppTool(id: 'hair', labelKey: 'smart_tools.hair_checker', icon: Icons.content_cut_outlined, group: ToolGroup.mindBody),
  AppTool(id: 'bones', labelKey: 'smart_tools.bone_cracking', icon: Icons.accessibility_new_outlined, group: ToolGroup.mindBody),
];

/// Extra tab tools - AI, voice recording, alerts, reminders.
const List<AppTool> kExtraTools = [
  AppTool(id: 'ai', labelKey: 'ai.title', icon: Icons.chat_bubble_outline, group: ToolGroup.extra),
  AppTool(id: 'voice', labelKey: 'smart_tools.voice_log', icon: Icons.mic_none_outlined, group: ToolGroup.extra),
  AppTool(id: 'alerts', labelKey: 'smart_tools.smart_alerts', icon: Icons.notifications_active_outlined, group: ToolGroup.extra),
  AppTool(id: 'notifications', labelKey: 'smart_tools.notifications', icon: Icons.notifications_outlined, group: ToolGroup.extra),
  AppTool(id: 'reminders', labelKey: 'reminders.title', icon: Icons.alarm_outlined, group: ToolGroup.extra),
  AppTool(id: 'syncvault', labelKey: 'sync.title', icon: Icons.security_outlined, group: ToolGroup.data),
];

/// Genuinely clinical / administrative tools — kept separate from
/// lifestyle tools instead of mixed into one flat grid.
const List<AppTool> kMedicalTools = [
  AppTool(id: 'pill', labelKey: 'smart_tools.pill_tracker', icon: Icons.medication_outlined, group: ToolGroup.care),
  AppTool(id: 'doctor', labelKey: 'smart_tools.doctor_appointments', icon: Icons.medical_services_outlined, group: ToolGroup.care),
  AppTool(id: 'insulin', labelKey: 'smart_tools.insulin_rotator', icon: Icons.vaccines_outlined, group: ToolGroup.care),
  AppTool(id: 'foot', labelKey: 'smart_tools.foot_diary', icon: Icons.directions_walk_outlined, group: ToolGroup.monitoring),
  AppTool(id: 'labs', labelKey: 'smart_tools.lab_results', icon: Icons.science_outlined, group: ToolGroup.monitoring),
  AppTool(id: 'cloud', labelKey: 'smart_tools.cloud_backup', icon: Icons.cloud_upload_outlined, group: ToolGroup.data),
  AppTool(id: 'localbackup', labelKey: 'smart_tools.local_backup', icon: Icons.save_outlined, group: ToolGroup.data),
];

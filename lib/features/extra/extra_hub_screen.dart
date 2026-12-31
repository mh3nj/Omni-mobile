import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/tools.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import '../../widgets/tracker_page.dart';
import '../ai/ai_chat_screen.dart';
import '../trackers/notification_center_screen.dart';
import '../trackers/placeholder_tracker_screen.dart';
import '../trackers/reminders_screen.dart';
import '../trackers/smart_alerts_screen.dart';
import '../trackers/sync_vault_center_screen.dart';
import '../trackers/voice_log_screen.dart';

class ExtraHubScreen extends StatelessWidget {
  const ExtraHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tools = kExtraTools;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          context.t('nav.extra').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: c.textTertiary),
        ),
        const SizedBox(height: 4),
        Text(
          context.t('extra.title'),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(context.t('extra.subtitle'), style: TextStyle(color: c.textTertiary, fontSize: 13), textAlign: TextAlign.center),
        const SizedBox(height: 22),

        // AI Assistant hero card
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AiChatScreen()),
            ),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [c.brand, c.brandHover],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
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
                    child: Icon(Icons.chat_bubble_outline_rounded, color: c.brandInk, size: 26),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t('ai.title'),
                          style: TextStyle(color: c.brandInk, fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          context.t('ai.subtitle'),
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
        const SizedBox(height: 24),

        // Tools grid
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
              for (final tool in tools.where((t) => t.id != 'ai'))
                OmniCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => switch (tool.id) {
                        'voice' => trackerPage(context, const VoiceLogScreen()),
                        'alerts' => const SmartAlertsScreen(),
                        'notifications' => const NotificationCenterScreen(),
                        'reminders' => const RemindersScreen(),
                        'syncvault' => const SyncVaultCenterScreen(),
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

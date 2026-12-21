import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/organ.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../body/body_map_screen.dart';
import '../home/home_screen.dart';
import '../lifestyle/lifestyle_hub_screen.dart';
import '../medical/medical_tools_screen.dart';
import '../extra/extra_hub_screen.dart';
import '../settings/settings_screen.dart';
import '../smart/synergy_dashboard_screen.dart';
import '../smart/intelligence_panels_screen.dart';
import '../trackers/tracker_router.dart';
import '../../widgets/omni_logo.dart';
import 'package:provider/provider.dart';

enum ShellTab { home, body, lifestyle, medical, smart, extra }

const _tabIcons = {
  ShellTab.home: Icons.home_outlined,
  ShellTab.body: Icons.accessibility_new_outlined,
  ShellTab.lifestyle: Icons.eco_outlined,
  ShellTab.medical: Icons.medical_services_outlined,
  ShellTab.smart: Icons.psychology_outlined,
  ShellTab.extra: Icons.apps_outlined,
};
const _tabActiveIcons = {
  ShellTab.home: Icons.home,
  ShellTab.body: Icons.accessibility_new,
  ShellTab.lifestyle: Icons.eco,
  ShellTab.medical: Icons.medical_services,
  ShellTab.smart: Icons.psychology,
  ShellTab.extra: Icons.apps,
};
const _tabLabelKeys = {
  ShellTab.home: 'nav.home',
  ShellTab.body: 'nav.body',
  ShellTab.lifestyle: 'nav.lifestyle',
  ShellTab.medical: 'nav.medical',
  ShellTab.smart: 'smart.tab_label',
  ShellTab.extra: 'nav.extra',
};

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  ShellTab _tab = ShellTab.home;
  String? _selectedOrgan;

  void _goTab(ShellTab tab) {
    setState(() {
      _tab = tab;
      _selectedOrgan = null;
    });
  }

  void _openOrgan(String id) => setState(() => _selectedOrgan = id);
  void _closeOrgan() => setState(() => _selectedOrgan = null);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 900;
    final c = context.colors;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: _buildAppBar(context, isDesktop),
      body: Row(
          children: [
            if (isDesktop) _DesktopSideRail(current: _tab, onSelect: _goTab),
            Expanded(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    child: SingleChildScrollView(
                      child: _buildBody(context),
                    ),
                  ),
              ),
            ),
          ],
        ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, bool isDesktop) {
    final c = context.colors;
    final theme = context.watch<ThemeController>();
    return AppBar(
      titleSpacing: 16,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const OmniLogo(size: 30),
          const SizedBox(width: 10),
          Text(context.t('app.name'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: c.textPrimary)),
        ],
      ),
      actions: [
        IconButton(
          tooltip: theme.isDark ? context.t('settings.light') : context.t('settings.dark'),
          icon: Icon(theme.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, color: c.textSecondary),
          onPressed: () => context.read<ThemeController>().toggle(),
        ),
        IconButton(
          tooltip: context.t('nav.settings'),
          icon: Icon(Icons.settings_outlined, color: c.textSecondary),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
        ),
        const SizedBox(width: 4),
      ],
      leading: _selectedOrgan != null
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: _closeOrgan,
              tooltip: context.t('nav.back_to_body'),
            )
          : null,
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_selectedOrgan != null) {
      return TrackerRouter(organId: _selectedOrgan!, onBack: _closeOrgan);
    }
    switch (_tab) {
      case ShellTab.home:
        return HomeScreen(
          onGoBody: () => _goTab(ShellTab.body),
          onGoLifestyle: () => _goTab(ShellTab.lifestyle),
          onGoMedical: () => _goTab(ShellTab.medical),
          onOpenOrgan: (id) => _openOrgan(id),
          onOpenSettings: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
        );
      case ShellTab.body:
        return BodyMapScreen(onOpenOrgan: _openOrgan);
      case ShellTab.lifestyle:
        return const LifestyleHubScreen();
      case ShellTab.medical:
        return const MedicalToolsScreen();
      case ShellTab.smart:
        return const SynergyDashboardScreen();
      case ShellTab.extra:
        return const ExtraHubScreen();
    }
  }

  Widget _buildBottomNav(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final tab in ShellTab.values)
              Expanded(
                child: _TabBarItem(
                  active: _tab == tab && _selectedOrgan == null,
                  icon: _tab == tab ? _tabActiveIcons[tab]! : _tabIcons[tab]!,
                  label: context.t(_tabLabelKeys[tab]!),
                  onTap: () => _goTab(tab),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TabBarItem extends StatelessWidget {
  final bool active;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _TabBarItem({required this.active, required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = active ? c.brand : c.textMuted;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _DesktopSideRail extends StatelessWidget {
  final ShellTab current;
  final void Function(ShellTab) onSelect;
  const _DesktopSideRail({required this.current, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 220,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
      decoration: BoxDecoration(border: Border(right: BorderSide(color: c.border))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final tab in ShellTab.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: _RailItem(
                active: current == tab,
                icon: current == tab ? _tabActiveIcons[tab]! : _tabIcons[tab]!,
                label: context.t(_tabLabelKeys[tab]!),
                onTap: () => onSelect(tab),
              ),
            ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  final bool active;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _RailItem({required this.active, required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: active ? c.brand : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: active ? c.brandInk : c.textSecondary),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: active ? c.brandInk : c.textSecondary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

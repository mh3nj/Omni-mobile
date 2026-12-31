import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/agent/omni_mcp.dart';
import '../../core/i18n/app_localizations.dart';
import '../../core/services/android_integration.dart';
import '../../core/services/data_portability.dart';
import '../../core/services/legacy_migration.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/omni_data.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/omni_logo.dart';
import '../ai/ai_chat_screen.dart';
import '../body/body_map_screen.dart';
import '../extra/extra_hub_screen.dart';
import '../health/health_connect_service.dart';
import '../home/home_screen.dart';
import '../lifestyle/lifestyle_hub_screen.dart';
import '../medical/medical_tools_screen.dart';
import '../quick_log/quick_log_commands.dart';
import '../quick_log/quick_log_sheet.dart';
import '../settings/settings_screen.dart';
import '../settings/theme_studio_screen.dart';
import '../smart/synergy_dashboard_screen.dart';
import '../trackers/tracker_router.dart';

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
  ShellTab.home: Icons.home_rounded,
  ShellTab.body: Icons.accessibility_new_rounded,
  ShellTab.lifestyle: Icons.eco_rounded,
  ShellTab.medical: Icons.medical_services_rounded,
  ShellTab.smart: Icons.psychology_rounded,
  ShellTab.extra: Icons.apps_rounded,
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

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  ShellTab _tab = ShellTab.home;
  String? _selectedOrgan;
  int _dataVersion = 0;
  DateTime? _lastBackPressTime;
  Timer? _backupTimer;
  bool _healthSyncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    omniDataRevision.addListener(_onDataRevision);
    _backupTimer = Timer.periodic(const Duration(minutes: 1), (_) => runAutoBackupIfDue());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await LocalStore.instance.init();
      await migrateLegacyStorage();
      await runAutoBackupIfDue();
      await _autoStartMcpIfNeeded();
      if (!mounted) return;
      _bindNativeIntegration();
    });
  }

  Future<void> _autoStartMcpIfNeeded() async {
    try {
      if (LocalStore.instance.getBool('omni_ai_mcp_autostart') != true) return;
      if (OmniMcpServer.instance.isRunning) return;
      final port = int.tryParse(LocalStore.instance.getString('omni_ai_mcp_port') ?? '8765') ?? 8765;
      final token = LocalStore.instance.getString('omni_ai_mcp_token') ?? '';
      final lan = LocalStore.instance.getBool('omni_ai_mcp_lan') ?? false;
      await OmniMcpServer.instance.start(port: port, token: token, allowLan: lan);
    } catch (_) {}
  }

  void _bindNativeIntegration() {
    AndroidIntegration.listen(_handleNativeLink);
    AndroidIntegration.initialLink().then((link) {
      if (link != null && mounted) _handleNativeLink(link);
    });
    _pushWidgetSummary();
    _pushWearSummary();
    _drainWearQueue();
    _autoSyncHealth();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _drainWearQueue();
      _autoSyncHealth();
    }
  }

  Future<void> _drainWearQueue() async {
    if (!AndroidIntegration.isSupported) return;
    final items = await AndroidIntegration.drainWearQueue();
    if (items.isEmpty) return;
    var applied = 0;
    for (final item in items) {
      final cmd = item['cmd']?.toString() ?? '';
      if (cmd.trim().isEmpty) continue;
      final outcome = await executeQuickLogCommand(cmd, t: (key) => key);
      if (outcome.ok) applied++;
    }
    if (applied > 0) {
      omniDataRevision.value = omniDataRevision.value + 1;
    }
  }

  Future<void> _autoSyncHealth() async {
    if (!AndroidIntegration.isSupported || _healthSyncing) return;
    _healthSyncing = true;
    try {
      final status = await AndroidIntegration.healthStatus();
      if (status['status'] != 'available') return;
      final granted = await AndroidIntegration.healthGranted();
      if (granted.isEmpty) return;
      await HealthConnectService.instance.sync();
    } catch (_) {
    } finally {
      _healthSyncing = false;
    }
  }

  Future<void> _pushWearSummary() async {
    if (!AndroidIntegration.isSupported) return;
    try {
      var tasks = 0;
      final raw = LocalStore.instance.getString('omni_core_v1');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map && decoded['tasks'] is List) {
          for (final item in decoded['tasks'] as List) {
            if (item is! Map) continue;
            final deleted = item['deletedAt'];
            final deletedFlag = deleted == true || (deleted is String && deleted.isNotEmpty);
            final status = (item['status'] ?? '').toString().toLowerCase();
            final done = item['done'] == true || item['completed'] == true || status == 'done' || status == 'completed';
            if (!deletedFlag && !done) tasks++;
          }
        }
      }
      final today = OmniData.todayYmd(DateTime.now());
      final water = LocalStore.instance
          .getList('omni_water')
          .where((e) => OmniData.entryDate(e) == today)
          .fold<int>(0, (sum, e) => sum + OmniData.waterMl(e).round());
      await AndroidIntegration.updateWearSummary(tasks: tasks, waterMl: water);
    } catch (_) {}
  }

  void _handleNativeLink(String link) {
    if (!mounted) return;
    final action = link.split('/').first.toLowerCase();
    switch (action) {
      case 'quick-log':
        _openQuickLog();
        break;
      case 'ai':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiChatScreen()));
        break;
      case 'body':
        _goTab(ShellTab.body);
        break;
      case 'lifestyle':
        _goTab(ShellTab.lifestyle);
        break;
      case 'medical':
        _goTab(ShellTab.medical);
        break;
      case 'smart':
        _goTab(ShellTab.smart);
        break;
      case 'extra':
        _goTab(ShellTab.extra);
        break;
      case 'settings':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
        break;
      default:
        _goTab(ShellTab.home);
    }
  }

  Future<void> _pushWidgetSummary() async {
    try {
      final today = OmniData.todayYmd(DateTime.now());
      final water = LocalStore.instance
          .getList('omni_water')
          .where((e) => OmniData.entryDate(e) == today)
          .fold<int>(0, (sum, e) => sum + OmniData.waterMl(e).round());
      final sleepList = OmniData.sortedNewest(LocalStore.instance.getList('omni_sleep'));
      final glucoseList = OmniData.sortedNewest(LocalStore.instance.getList('omni_glucose'));
      final sleep = sleepList.isEmpty ? 0.0 : (OmniData.sleepHours(sleepList.first) ?? 0.0);
      final glucose = glucoseList.isEmpty ? 0.0 : OmniData.glucoseMgDl(glucoseList.first).toDouble();
      await AndroidIntegration.updateWidget(waterMl: water, sleepHours: sleep, glucoseMgDl: glucose);
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    omniDataRevision.removeListener(_onDataRevision);
    _backupTimer?.cancel();
    super.dispose();
  }

  void _onDataRevision() {
    if (mounted) setState(() => _dataVersion++);
    _pushWidgetSummary();
    _pushWearSummary();
  }

  Future<void> _openQuickLog() async {
    await showQuickLogSheet(context, onLogged: () {
      if (mounted) setState(() => _dataVersion++);
      _pushWidgetSummary();
      _pushWearSummary();
    });
  }

  void _openThemeStudio() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ThemeStudioScreen()));
  }

  void _goTab(ShellTab tab) {
    setState(() {
      _tab = tab;
      _selectedOrgan = null;
    });
  }

  void _openOrgan(String id) => setState(() => _selectedOrgan = id);
  void _closeOrgan() => setState(() => _selectedOrgan = null);

  bool _onPopInvoked() {
    if (_selectedOrgan != null) {
      _closeOrgan();
      return false;
    }
    if (_tab != ShellTab.home) {
      _goTab(ShellTab.home);
      return false;
    }

    final now = DateTime.now();
    if (_lastBackPressTime == null || now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      final msg = context.t('common.press_back_again_to_exit');
      final snackBarMsg = msg == 'common.press_back_again_to_exit' ? 'Press back again to exit' : msg;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.info_outline, size: 16, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text(snackBarMsg, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5))),
            ],
          ),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 80),
        ),
      );
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 900;
    final c = context.colors;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final allowPop = _onPopInvoked();
        if (allowPop) {
          Navigator.of(context).pop(result);
        }
      },
      child: Scaffold(
        backgroundColor: c.bgPrimary,
        extendBody: true,
        extendBodyBehindAppBar: true,
        appBar: _buildAppBar(context, isDesktop),
        body: SafeArea(
          bottom: false,
          child: Row(
            children: [
              if (isDesktop) _DesktopSideRail(current: _tab, onSelect: _goTab),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, isDesktop ? 16 : 90),
                      child: SingleChildScrollView(
                        child: _buildBody(context),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: isDesktop ? null : _buildMobileBottomBar(context),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, bool isDesktop) {
    final c = context.colors;
    final theme = context.watch<ThemeController>();
    return PreferredSize(
      preferredSize: const Size.fromHeight(60),
      child: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            color: c.bgPrimary.withValues(alpha: 0.82),
            child: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              titleSpacing: 16,
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const OmniLogo(size: 30),
                  const SizedBox(width: 10),
                  Text(
                    context.t('app.name'),
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19, color: c.textPrimary, letterSpacing: -0.3),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: context.t('quick_log.title'),
                  icon: Icon(Icons.bolt, color: c.brand),
                  onPressed: _openQuickLog,
                ),
                IconButton(
                  tooltip: context.t('theme_studio.title'),
                  icon: Icon(Icons.palette_outlined, color: c.textSecondary),
                  onPressed: _openThemeStudio,
                ),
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
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: _closeOrgan,
                      tooltip: context.t('nav.back_to_body'),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final Widget content;
    if (_selectedOrgan != null) {
      content = TrackerRouter(organId: _selectedOrgan!, onBack: _closeOrgan);
    } else {
      switch (_tab) {
        case ShellTab.home:
          content = HomeScreen(
            onGoBody: () => _goTab(ShellTab.body),
            onGoLifestyle: () => _goTab(ShellTab.lifestyle),
            onGoMedical: () => _goTab(ShellTab.medical),
            onOpenOrgan: (id) => _openOrgan(id),
            onOpenSettings: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
            onOpenQuickLog: _openQuickLog,
          );
          break;
        case ShellTab.body:
          content = BodyMapScreen(onOpenOrgan: _openOrgan);
          break;
        case ShellTab.lifestyle:
          content = const LifestyleHubScreen();
          break;
        case ShellTab.medical:
          content = const MedicalToolsScreen();
          break;
        case ShellTab.smart:
          content = SynergyDashboardScreen(
            onOpenQuickLog: _openQuickLog,
            onNavigateOrgan: _openOrgan,
          );
          break;
        case ShellTab.extra:
          content = const ExtraHubScreen();
          break;
      }
    }
    return KeyedSubtree(
      key: ValueKey('$_tab-$_dataVersion-${_selectedOrgan ?? ''}'),
      child: content,
    );
  }

  Widget _buildMobileBottomBar(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        decoration: BoxDecoration(
          color: c.surface.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: c.border.withValues(alpha: 0.6)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: c.isDark ? 0.45 : 0.08),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final tab in ShellTab.values)
                  Expanded(
                    child: _MobileTabItem(
                      active: _tab == tab && _selectedOrgan == null,
                      icon: _tabIcons[tab]!,
                      activeIcon: _tabActiveIcons[tab]!,
                      label: context.t(_tabLabelKeys[tab]!),
                      onTap: () => _goTab(tab),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileTabItem extends StatelessWidget {
  final bool active;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final VoidCallback onTap;

  const _MobileTabItem({
    required this.active,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = active ? c.brand : c.textMuted;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: active ? c.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              duration: const Duration(milliseconds: 200),
              scale: active ? 1.15 : 1.0,
              child: Icon(active ? activeIcon : icon, color: color, size: 20),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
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

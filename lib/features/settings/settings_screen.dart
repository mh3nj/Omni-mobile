import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/local_sync_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/omni_card.dart';
import '../ai/ai_chat_screen.dart';
import '../ai/ai_tools_screen.dart';
import '../ai/ai_utils.dart';
import '../trackers/cloud_backup_screen.dart';
import '../trackers/local_backup_screen.dart';
import 'export_import_screen.dart';
import 'health_connect_screen.dart';
import 'theme_studio_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _nameController = TextEditingController();
  final _syncService = LocalSyncService();
  bool _isHosting = false;
  bool _syncing = false;
  String _glucoseUnit = 'mg/dL';
  String _unitSystem = 'metric';

  @override
  void initState() {
    super.initState();
    _isHosting = _syncService.isHosting;
    _loadName();
  }

  Future<void> _loadName() async {
    await LocalStore.instance.init();
    final name = LocalStore.instance.getString('omni_user_name') ?? '';
    final glu = LocalStore.instance.getString('omni_glucose_unit') ?? 'mg/dL';
    final lastHost = LocalStore.instance.getString('omni_last_sync_host') ?? '';
    var unitSystem = 'metric';
    final prefsRaw = LocalStore.instance.getString('omni_settings');
    if (prefsRaw != null && prefsRaw.isNotEmpty) {
      try {
        final prefs = jsonDecode(prefsRaw);
        if (prefs is Map && prefs['unitSystem'] == 'imperial') unitSystem = 'imperial';
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _nameController.text = name;
        _manualIpCtrl.text = lastHost;
        _glucoseUnit = glu == 'mmol/L' ? 'mmol/L' : 'mg/dL';
        _unitSystem = unitSystem;
      });
    }
  }

  Future<void> _setGlucoseUnit(String unit) async {
    await LocalStore.instance.setString('omni_glucose_unit', unit);
    if (mounted) setState(() => _glucoseUnit = unit);
  }

  Future<void> _setUnitSystem(String system) async {
    Map<String, dynamic> prefs = {};
    final raw = LocalStore.instance.getString('omni_settings');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) prefs = Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    prefs['unitSystem'] = system;
    await LocalStore.instance.setString('omni_settings', jsonEncode(prefs));
    if (mounted) setState(() => _unitSystem = system);
  }

  void _pushWrapped(Widget child) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (ctx) => Scaffold(
        backgroundColor: ctx.colors.bgPrimary,
        appBar: AppBar(title: const Text('Omni')),
        body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child),
      ),
    ));
  }

  Future<void> _openAiSettings() async {
    final settings = await loadSettings();
    if (!mounted) return;
    final result = await Navigator.of(context).push<AiSettings>(
      MaterialPageRoute(builder: (_) => AiSettingsScreen(settings: settings)),
    );
    if (result is AiSettings) await saveSettings(result);
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    await LocalStore.instance.setString('omni_user_name', name);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('settings.user_name_saved'))),
      );
    }
  }

  Future<void> _clearData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.t('settings.clear_all_data')),
        content: Text(context.t('settings.clear_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(context.t('common.cancel'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(context.t('settings.clear_all_data'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await LocalStore.instance.init();
    await LocalStore.instance.clearAll();
    if (mounted) {
      setState(() {
        _nameController.text = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('settings.clear_success'))),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _manualIpCtrl.dispose();
    super.dispose();
  }

  TextEditingController _manualIpCtrl = TextEditingController();

  Future<void> _toggleHosting() async {
    if (_isHosting) {
      await _syncService.stopHosting();
      if (mounted) setState(() => _isHosting = false);
    } else {
      final ok = await _syncService.startHosting();
      if (!mounted) return;
      if (ok) {
        setState(() => _isHosting = true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('sync.error_${_syncService.lastErrorCode ?? 'port_busy'}'))),
        );
      }
    }
  }


  String _syncErrorText(BuildContext context, Object error) {
    if (error is LocalSyncException) {
      if (error.code == 'http_status') {
        return context.t('sync.error_http_status', {'status': '${error.status ?? ''}'});
      }
      final key = 'sync.error_${error.code}';
      final text = context.t(key);
      if (text != key) return text;
    }
    return context.t('sync.error_host_error');
  }

  Future<void> _syncNow() async {
    if (_syncing) return;
    final address = _manualIpCtrl.text.trim();
    if (address.isEmpty) return;
    setState(() => _syncing = true);
    try {
      final result = await _syncService.syncWithHostAddress(address);
      await LocalStore.instance.setString('omni_last_sync_host', address);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.t('sync.sync_stats', {
              'added': '${result['added']}',
              'updated': '${result['updated']}',
            }),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_syncErrorText(context, e))),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final locale = context.watch<LocaleController>();
    final theme = context.watch<ThemeController>();

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('settings.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(context.t('settings.user_name'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary)),
          const SizedBox(height: 10),
          OmniCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: context.t('settings.user_name'),
                    hintText: context.t('settings.user_name_placeholder'),
                    helperText: context.t('settings.user_name_note'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _saveName,
                    child: Text(context.t('common.save')),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Text(context.t('settings.theme'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary)),
          const SizedBox(height: 10),
          OmniCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.palette_outlined, size: 20, color: c.brand),
                  title: Text(context.t('theme_studio.title'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary)),
                  subtitle: Text(
                    theme.activeTheme?.name ?? context.t('theme_studio.presets_desc'),
                    style: TextStyle(fontSize: 11.5, color: c.textMuted),
                  ),
                  trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ThemeStudioScreen())),
                ),
                Divider(height: 1, color: c.border),
                _RadioRow(
                  label: context.t('settings.light'),
                  icon: Icons.light_mode_outlined,
                  selected: theme.activeTheme == null && theme.mode == ThemeMode.light,
                  onTap: () => context.read<ThemeController>().setMode(ThemeMode.light),
                ),
                Divider(height: 1, color: c.border),
                _RadioRow(
                  label: context.t('settings.dark'),
                  icon: Icons.dark_mode_outlined,
                  selected: theme.activeTheme == null && theme.mode == ThemeMode.dark,
                  onTap: () => context.read<ThemeController>().setMode(ThemeMode.dark),
                ),
                Divider(height: 1, color: c.border),
                _RadioRow(
                  label: context.t('settings.theme_system'),
                  icon: Icons.settings_suggest_outlined,
                  selected: theme.activeTheme == null && theme.mode == ThemeMode.system,
                  onTap: () => context.read<ThemeController>().setMode(ThemeMode.system),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Text(context.t('settings.language'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary)),
          const SizedBox(height: 10),
          OmniCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < kSupportedLocales.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: c.border),
                  _RadioRow(
                    label: kLanguageNativeNames[kSupportedLocales[i].languageCode]!,
                    icon: Icons.language,
                    selected: locale.locale.languageCode == kSupportedLocales[i].languageCode,
                    onTap: () => context.read<LocaleController>().setLocale(kSupportedLocales[i]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 26),
          Text(context.t('sync.title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary)),
          const SizedBox(height: 10),
          OmniCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.wifi_tethering, size: 18, color: c.brand),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.t('sync.local_sync'),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary),
                      ),
                    ),
                    Switch(
                      value: _isHosting,
                      onChanged: (_) => _toggleHosting(),
                      activeColor: c.brand,
                    ),
                  ],
                ),
                if (_isHosting) ...[
                  const SizedBox(height: 8),
                  Text(
                    context.t('sync.hosting_at').replaceAll('{{ip}}', _syncService.hostingAddress ?? '...'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textSecondary, fontFamily: 'monospace'),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  context.t('sync.enter_ip'),
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.textSecondary),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _manualIpCtrl,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  enabled: !_syncing,
                  decoration: InputDecoration(
                    hintText: context.t('settings.local_ip_placeholder'),
                    prefixIcon: const Icon(Icons.lan_outlined, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _syncNow(),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _syncing ? null : _syncNow,
                    icon: _syncing
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.sync, size: 18),
                    label: Text(_syncing ? context.t('sync.syncing') : context.t('sync.sync_now')),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Text(context.t('sync.preferences_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary)),
          const SizedBox(height: 10),
          OmniCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t('sync.glucose_unit'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final u in const ['mg/dL', 'mmol/L'])
                      ChoiceChip(
                        label: Text(u, style: const TextStyle(fontSize: 12)),
                        selected: _glucoseUnit == u,
                        selectedColor: c.brand,
                        labelStyle: TextStyle(color: _glucoseUnit == u ? c.brandInk : c.textSecondary),
                        backgroundColor: c.bgTertiary,
                        onSelected: (_) => _setGlucoseUnit(u),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(context.t('sync.unit_system'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final u in const ['metric', 'imperial'])
                      ChoiceChip(
                        label: Text(u == 'metric' ? 'kg / ml' : 'lbs / oz', style: const TextStyle(fontSize: 12)),
                        selected: _unitSystem == u,
                        selectedColor: c.brand,
                        labelStyle: TextStyle(color: _unitSystem == u ? c.brandInk : c.textSecondary),
                        backgroundColor: c.bgTertiary,
                        onSelected: (_) => _setUnitSystem(u),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Text(context.t('settings.export_data'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary)),
          const SizedBox(height: 10),
          OmniCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.print_outlined, color: c.brand),
                  title: Text(context.t('synergy.print_dossier'), style: const TextStyle(fontSize: 13.5)),
                  subtitle: Text(context.t('intel.brief_subtitle'), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: c.textMuted)),
                  trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExportImportScreen())),
                ),
                Divider(height: 1, color: c.border),
                ListTile(
                  leading: Icon(Icons.import_export, color: c.brand),
                  title: Text(context.t('settings.export_data'), style: const TextStyle(fontSize: 13.5)),
                  subtitle: Text(context.t('export_formats.title'), style: TextStyle(fontSize: 11, color: c.textMuted)),
                  trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExportImportScreen())),
                ),
                Divider(height: 1, color: c.border),
                ListTile(
                  leading: Icon(Icons.inventory_2_outlined, color: c.brand),
                  title: Text(context.t('backup.local_title'), style: const TextStyle(fontSize: 13.5)),
                  trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                  onTap: () => _pushWrapped(const LocalBackupScreen()),
                ),
                Divider(height: 1, color: c.border),
                ListTile(
                  leading: Icon(Icons.cloud_outlined, color: c.brand),
                  title: Text(context.t('cloud.title'), style: const TextStyle(fontSize: 13.5)),
                  trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                  onTap: () => _pushWrapped(const CloudBackupScreen()),
                ),
                Divider(height: 1, color: c.border),
                ListTile(
                  leading: Icon(Icons.smart_toy_outlined, color: c.brand),
                  title: Text(context.t('ai.settings.title'), style: const TextStyle(fontSize: 13.5)),
                  trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                  onTap: _openAiSettings,
                ),
                Divider(height: 1, color: c.border),
                ListTile(
                  leading: Icon(Icons.terminal_outlined, color: c.brand),
                  title: Text(context.t('ai.tools.title'), style: const TextStyle(fontSize: 13.5)),
                  subtitle: Text(
                    context.t('ai.tools.subtitle'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: c.textMuted),
                  ),
                  trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiToolsScreen())),
                ),
                Divider(height: 1, color: c.border),
                ListTile(
                  leading: Icon(Icons.health_and_safety_outlined, color: c.brand),
                  title: Text(context.t('health.title'), style: const TextStyle(fontSize: 13.5)),
                  subtitle: Text(
                    context.t('health.desc'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: c.textMuted),
                  ),
                  trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HealthConnectScreen())),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Text(context.t('settings.danger_zone'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.red.shade400)),
          const SizedBox(height: 10),
          OmniCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: Colors.red.shade400),
              title: Text(context.t('settings.clear_all_data'), style: TextStyle(color: Colors.red.shade400, fontSize: 13.5)),
              trailing: Icon(Icons.chevron_right, size: 18, color: c.textMuted),
              onTap: _clearData,
            ),
          ),
        ],
      ),
    );
  }
}

class _RadioRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _RadioRow({required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 18, color: c.textSecondary),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: TextStyle(fontSize: 14, color: c.textPrimary, fontWeight: FontWeight.w500))),
            if (selected) Icon(Icons.check_circle, size: 19, color: c.brand) else Icon(Icons.circle_outlined, size: 19, color: c.borderMedium),
          ],
        ),
      ),
    );
  }
}

String _formatAgo(DateTime dt, BuildContext context) {
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 10) return context.t('settings.just_now');
  if (diff.inMinutes < 1) return context.t('settings.seconds_ago', {'count': '${diff.inSeconds}'});
  if (diff.inHours < 1) return context.t('settings.minutes_ago', {'count': '${diff.inMinutes}'});
  if (diff.inDays < 1) return context.t('settings.hours_ago', {'count': '${diff.inHours}'});
  return context.t('settings.days_ago', {'count': '${diff.inDays}'});
}

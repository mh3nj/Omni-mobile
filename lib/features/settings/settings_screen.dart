import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/local_sync_service.dart';
import '../../core/storage/omni_sync_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/omni_card.dart';
import '../ai/ai_chat_screen.dart';
import '../ai/ai_utils.dart';
import '../trackers/cloud_backup_screen.dart';
import '../trackers/local_backup_screen.dart';
import 'export_import_screen.dart';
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
  bool _discovering = false;
  bool _syncing = false;
  Map<String, DateTime> _peers = {};
  String? _connectedHost;
  List<String> _conflictKeys = [];
  String _glucoseUnit = 'mg/dL';
  String _unitSystem = 'metric';

  @override
  void initState() {
    super.initState();
    _loadName();
    _initSync();
  }

  Future<void> _loadName() async {
    await LocalStore.instance.init();
    final name = LocalStore.instance.getString('omni_user_name') ?? '';
    final glu = LocalStore.instance.getString('omni_glucose_unit') ?? 'mg/dL';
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
    _syncService.dispose();
    super.dispose();
  }

  Future<void> _initSync() async {
    _syncService.onPeersChanged = () {
      if (mounted) {
        setState(() {
          _peers = Map.from(_syncService.peers);
        });
      }
    };
    _syncService.onConflictDetected = () {
      if (mounted) {
        setState(() {
          _conflictKeys = _syncService.conflictKeys;
        });
      }
    };
    _syncService.onSyncComplete = () {
      if (mounted) {
        setState(() {
          _syncing = false;
          _conflictKeys = _syncService.conflictKeys;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('sync.sync_complete'))),
        );
      }
    };
  }

  TextEditingController _manualIpCtrl = TextEditingController();

  Future<void> _toggleHosting() async {
    if (_isHosting) {
      await _syncService.stopHosting();
      await _syncService.stopDiscovery();
      setState(() {
        _isHosting = false;
        _discovering = false;
        _peers = {};
        _connectedHost = null;
      });
    } else {
      final ok = await _syncService.startHosting();
      if (ok && mounted) {
        setState(() {
          _isHosting = true;
          _discovering = false;
          _connectedHost = _syncService.hostIp;
        });
      }
    }
  }

  /// Manually scan for peers on the LAN. Only available when hosting.
  /// Discovery is one-shot: sends a single broadcast, listens for 10s,
  /// then closes the socket. No periodic timer — cannot freeze.
  Future<void> _scanPeers() async {
    if (!_isHosting || _discovering) return;
    setState(() => _discovering = true);
    await _syncService.discoverPeers();
    if (mounted) setState(() {
      _discovering = false;
      _peers = Map.from(_syncService.peers);
    });
  }

  Future<void> _connectToPeer(String ip) async {
    await _syncService.setHost(ip);
    setState(() {
      _connectedHost = ip;
      _discovering = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${context.t('sync.connecting_to')} $ip')),
    );
  }

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    try {
      await _syncService.syncWithHost();
    } catch (e) {
      // Conflicts are handled via onConflictDetected callback
      if (mounted) {
        setState(() {
          _conflictKeys = _syncService.conflictKeys;
        });
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _resolveConflict(String key, Resolution choice) async {
    await _syncService.resolveConflict(key, choice);
    if (mounted) {
      setState(() {
        _conflictKeys = _syncService.conflictKeys;
      });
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
                const SizedBox(height: 12),
                if (_isHosting) ...[
                  Text(
                    context.t('sync.hosting_at').replaceAll('{{ip}}', _syncService.hostIp ?? '?'),
                    style: TextStyle(fontSize: 11.5, color: c.textMuted),
                  ),
                  const SizedBox(height: 8),
                  if (!_discovering && _peers.isEmpty)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _scanPeers,
                        icon: const Icon(Icons.search, size: 16),
                        label: Text(context.t('sync.scan_peers')),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
                if (_isHosting && _peers.isEmpty && !_discovering) ...[
                  Text(context.t('sync.manual_ip'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualIpCtrl,
                          decoration: InputDecoration(
                            labelText: context.t('sync.enter_ip'),
                            hintText: '192.168.1.x',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _manualIpCtrl.text.trim().isEmpty ? null : () => _connectToPeer(_manualIpCtrl.text.trim()),
                        child: Text(context.t('sync.connect')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                if (_discovering || _peers.isNotEmpty) ...[
                  Text(context.t('sync.nearby_devices'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
                  const SizedBox(height: 8),
                  if (_peers.isEmpty)
                    Text(context.t('sync.scanning'), style: TextStyle(fontSize: 11.5, color: c.textMuted))
                  else
                    ..._peers.entries.map((e) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(e.key, style: TextStyle(fontSize: 13, color: c.textPrimary)),
                          subtitle: Text(context.t('settings.last_seen', {'when': _formatAgo(e.value, context)}), style: TextStyle(fontSize: 10.5, color: c.textMuted)),
                          trailing: ElevatedButton(
                            onPressed: _connectedHost == e.key ? null : () => _connectToPeer(e.key),
                            child: Text(_connectedHost == e.key ? context.t('sync.connected') : context.t('sync.connect')),
                          ),
                        )),
                  const SizedBox(height: 12),
                ],
                if (_connectedHost != null) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _syncing ? null : _syncNow,
                      icon: _syncing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.sync, size: 18),
                      label: Text(_syncing ? context.t('sync.syncing') : context.t('sync.sync_now')),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_conflictKeys.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.warning_amber, color: Colors.orange, size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                context.t('sync.conflicts_found').replaceAll('{{count}}', _conflictKeys.length.toString()),
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.orange.shade700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ..._conflictKeys.take(5).map((k) => _ConflictRow(
                              conflictKey: k,
                              entry: _syncService.pendingConflicts[k]!,
                              onResolve: (choice) => _resolveConflict(k, choice),
                            )),
                        if (_conflictKeys.length > 5)
                          Text(
                            context.t('sync.more_conflicts').replaceAll('{{count}}', (_conflictKeys.length - 5).toString()),
                            style: TextStyle(fontSize: 10.5, color: c.textMuted),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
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

class _ConflictRow extends StatelessWidget {
  final String conflictKey;
  final ConflictEntry entry;
  final void Function(Resolution) onResolve;
  _ConflictRow({required this.conflictKey, required this.entry, required this.onResolve});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(conflictKey, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.textPrimary)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('sync.your_version'), style: TextStyle(fontSize: 9.5, color: c.textMuted)),
                    const SizedBox(height: 2),
                    Text(entry.localPreview, style: TextStyle(fontSize: 10.5, color: c.textSecondary)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('sync.their_version'), style: TextStyle(fontSize: 9.5, color: c.textMuted)),
                    const SizedBox(height: 2),
                    Text(entry.remotePreview, style: TextStyle(fontSize: 10.5, color: c.textSecondary)),
                  ],
                ),
              ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _ConflictButton(
                  label: context.t('sync.keep_yours'),
                  color: Colors.blue,
                  onTap: () => onResolve(Resolution.local),
                ),
                const SizedBox(width: 6),
                _ConflictButton(
                  label: context.t('sync.keep_theirs'),
                  color: Colors.green,
                  onTap: () => onResolve(Resolution.remote),
                ),
                const SizedBox(width: 6),
                _ConflictButton(
                  label: context.t('sync.merge_both'),
                  color: Colors.orange,
                  onTap: () => onResolve(Resolution.merge),
                ),
              ],
          ),
        ],
      ),
    );
  }
}

class _ConflictButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ConflictButton({required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: color),
          ),
        ),
      ),
    );
  }
}

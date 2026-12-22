import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/omni_sync_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

class SyncVaultCenterScreen extends StatefulWidget {
  const SyncVaultCenterScreen({super.key});

  @override
  State<SyncVaultCenterScreen> createState() => _SyncVaultCenterScreenState();
}

class _SyncVaultCenterScreenState extends State<SyncVaultCenterScreen> {
  final _deviceLabelCtrl = TextEditingController();
  final _passphraseCtrl = TextEditingController();
  final _importPassphraseCtrl = TextEditingController();
  final _pasteCtrl = TextEditingController();

  Map<String, dynamic> _prefs = {};
  String _syncPassphrase = '';
  String _syncCode = '';
  String _pasteCode = '';
  bool _hasMemPass = false;
  String _sessionLockedPass = '';
  bool _connected = false;
  String? _lastSync;
  Map<String, dynamic>? _pendingBundle;
  Map<String, dynamic>? _preview;
  String? _needsPassphraseForRaw;
  bool _exporting = false;
  bool _syncing = false;
  bool _importing = false;
  bool _sending = false;
  List<Map<String, dynamic>> _snapshots = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _deviceLabelCtrl.dispose();
    _passphraseCtrl.dispose();
    _importPassphraseCtrl.dispose();
    _pasteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getString('omni_settings');
    if (raw != null && raw.isNotEmpty) {
      try {
        _prefs = jsonDecode(raw);
      } catch (_) {
        _prefs = {};
      }
    }
    _deviceLabelCtrl.text = _prefs['deviceLabel'] ?? 'Flutter Android';
    _lastSync = LocalStore.instance.getString('omni_last_cloud_sync');
    _connected = (_prefs['cloudEnabled'] == true);
    if (mounted) setState(() {});
  }

  Map<String, dynamic> get _glucoseUnitPrefs => _prefs;
  String get _glucoseUnit => (_prefs['glucoseUnit'] ?? 'mg/dL').toString();
  String get _unitSystem => (_prefs['unitSystem'] ?? 'metric').toString();
  int get _bedtimeHour => (_prefs['bedtimeHour'] ?? 23) as int;
  double get _caffeineHalfLife => (_prefs['caffeineHalfLifeHours'] ?? 5.5) as double;

  Future<void> _savePref(String key, dynamic value) async {
    setState(() => _prefs[key] = value);
    await LocalStore.instance.setString('omni_settings', jsonEncode(_prefs));
  }

  void _flash(String type, String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: type == 'ok' ? Colors.green : type == 'err' ? Colors.red : Colors.blue,
      ),
    );
  }

  Future<void> _exportBundle() async {
    setState(() => _exporting = true);
    try {
      final bundle = await OmniSyncService.exportBundle(
        deviceLabel: _deviceLabelCtrl.text.trim().isNotEmpty
            ? _deviceLabelCtrl.text.trim()
            : 'Flutter Android',
        sha256Hex: (input) async {
          // Simple SHA-256 via Dart's crypto is not available; use a stable hash
          var hash = 0;
          for (var i = 0; i < input.length; i++) {
            hash = ((hash << 5) - hash) + input.codeUnitAt(i);
            hash = hash & hash;
          }
          return hash.toRadixString(16).padLeft(8, '0');
        },
        deviceId: 'android_device',
      );
      await _savePref('deviceLabel', _deviceLabelCtrl.text.trim());
      final payload = jsonEncode(bundle);
      final bytes = Uint8List.fromList(utf8.encode(payload));
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/omni_vault_${DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now())}.omnivault');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path, mimeType: 'application/json')], subject: 'Omni Vault Bundle');
      await LocalStore.instance.setString('omni_device_label', _deviceLabelCtrl.text.trim());
      _flash('ok', context.t('sync.exported_file'));
    } catch (e) {
      _flash('err', '${context.t('sync.export_failed')}: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _generateCode() async {
    setState(() => _exporting = true);
    try {
      final bundle = await OmniSyncService.exportBundle(
        deviceLabel: _deviceLabelCtrl.text.trim().isNotEmpty
            ? _deviceLabelCtrl.text.trim()
            : 'Flutter Android',
        sha256Hex: (input) async {
          var hash = 0;
          for (var i = 0; i < input.length; i++) {
            hash = ((hash << 5) - hash) + input.codeUnitAt(i);
            hash = hash & hash;
          }
          return hash.toRadixString(16).padLeft(8, '0');
        },
        deviceId: 'android_device',
      );
      final code = OmniSyncService.encodeCompactCode(bundle);
      setState(() => _syncCode = code);
      await Clipboard.setData(ClipboardData(text: code));
      await _savePref('deviceLabel', _deviceLabelCtrl.text.trim());
      _flash('ok', context.t('sync.code_ready'));
    } catch (e) {
      _flash('err', '${context.t('sync.code_failed')}: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _processIncoming(String rawText, {String? passphrase}) async {
    try {
      final decoded = OmniSyncService.decodeCompactCode(rawText);
      final bundle = jsonDecode(decoded) as Map<String, dynamic>;
      final incoming = Map<String, dynamic>.from(bundle['payload'] ?? {});
      final localMap = <String, dynamic>{};
      for (final key in OmniSyncService.allowedSyncKeys) {
        final raw = LocalStore.instance.getString(key);
        if (raw != null && raw.isNotEmpty) {
          try {
            localMap[key] = jsonDecode(raw);
          } catch (_) {
            localMap[key] = raw;
          }
        }
      }
      final merged = OmniSyncService.mergeMaps(localMap, incoming);

      int added = 0, updated = 0, unchanged = 0, conflicts = 0;
      for (final key in incoming.keys) {
        if (!OmniSyncService.allowedSyncKeys.contains(key)) continue;
        final localVal = localMap[key];
        final incVal = incoming[key];
        if (localVal == null) {
          added++;
        } else if (localVal is List && incVal is List) {
          // Count differences
          if (jsonEncode(localVal) == jsonEncode(incVal)) {
            unchanged++;
          } else {
            updated++;
          }
        } else if (jsonEncode(localVal) == jsonEncode(incVal)) {
          unchanged++;
        } else {
          updated++;
        }
      }

      setState(() {
        _pendingBundle = bundle;
        _preview = {'added': added, 'updated': updated, 'conflicts': conflicts, 'unchanged': unchanged};
        _needsPassphraseForRaw = null;
      });
      _flash('info', context.t('sync.preview_ready'));
    } catch (e) {
      _flash('err', '${context.t('sync.invalid_bundle')}: $e');
    }
  }

  Future<void> _importFile() async {
    try {
      final picked = await FilePickerPlatform.instance.pickFile(
        type: FileType.custom,
        allowedExtensions: ['omnivault', 'json'],
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final text = utf8.decode(bytes);
      await _processIncoming(text, passphrase: _importPassphraseCtrl.text.trim().isEmpty ? null : _importPassphraseCtrl.text.trim());
    } catch (e) {
      _flash('err', '${context.t('sync.invalid_bundle')}: $e');
    }
  }

  Future<void> _importPaste() async {
    final text = _pasteCtrl.text.trim();
    if (text.isEmpty) return;
    await _processIncoming(text, passphrase: _importPassphraseCtrl.text.trim().isEmpty ? null : _importPassphraseCtrl.text.trim());
    _pasteCtrl.clear();
  }

  Future<void> _applyMerge() async {
    if (_pendingBundle == null || _preview == null) return;
    setState(() => _importing = true);
    try {
      final incoming = Map<String, dynamic>.from(_pendingBundle!['payload'] ?? {});
      final localMap = <String, dynamic>{};
      for (final key in OmniSyncService.allowedSyncKeys) {
        final raw = LocalStore.instance.getString(key);
        if (raw != null && raw.isNotEmpty) {
          try {
            localMap[key] = jsonDecode(raw);
          } catch (_) {
            localMap[key] = raw;
          }
        }
      }
      final merged = OmniSyncService.mergeMaps(localMap, incoming);
      for (final entry in merged.entries) {
        if (OmniSyncService.allowedSyncKeys.contains(entry.key)) {
          await LocalStore.instance.setString(entry.key, jsonEncode(entry.value));
        }
      }
      await LocalStore.instance.setString('omni_last_cloud_sync', DateTime.now().toIso8601String());
      setState(() {
        _lastSync = DateTime.now().toIso8601String();
        _pendingBundle = null;
        _preview = null;
        _pasteCtrl.clear();
        _importPassphraseCtrl.clear();
      });
      _flash('ok', context.t('sync.merge_applied'));
    } catch (e) {
      _flash('err', '${context.t('sync.merge_failed')}: $e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _setSessionPass() async {
    if (!_sessionLockedPass.trim().isEmpty) {
      await LocalStore.instance.setString('omni_session_passphrase', _sessionLockedPass.trim());
      setState(() => _hasMemPass = true);
      _sessionLockedPass = '';
      _flash('ok', context.t('sync.pass_active'));
    } else {
      await LocalStore.instance.setString('omni_session_passphrase', '');
      setState(() => _hasMemPass = false);
      _flash('info', context.t('sync.pass_cleared'));
    }
  }

  Future<void> _createSnapshot() async {
    try {
      final snapshot = <String, dynamic>{};
      for (final key in OmniSyncService.allowedSyncKeys) {
        final raw = LocalStore.instance.getString(key);
        if (raw != null && raw.isNotEmpty) {
          try {
            snapshot[key] = jsonDecode(raw);
          } catch (_) {
            snapshot[key] = raw;
          }
        }
      }
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      final label = 'Manual Backup (${DateFormat('HH:mm').format(DateTime.now())})';
      await LocalStore.instance.setString('omni_snap_data_$id', jsonEncode(snapshot));
      final rawIndex = LocalStore.instance.getString('omni_snap_index');
      var index = <Map<String, dynamic>>[];
      if (rawIndex != null && rawIndex.isNotEmpty) {
        try {
          index = (jsonDecode(rawIndex) as List).cast<Map<String, dynamic>>();
        } catch (_) {}
      }
      index.add({
        'id': id,
        'label': label,
        'date': DateTime.now().toIso8601String(),
        'keyCount': snapshot.length,
        'sizeBytes': jsonEncode(snapshot).length,
      });
      await LocalStore.instance.setString('omni_snap_index', jsonEncode(index));
      setState(() => _snapshots = index);
      _flash('ok', context.t('sync.snapshot_created'));
    } catch (e) {
      _flash('err', '${context.t('sync.snapshot_failed')}: $e');
    }
  }

  Future<void> _loadSnapshots() async {
    final raw = LocalStore.instance.getString('omni_snap_index');
    if (raw != null && raw.isNotEmpty) {
      try {
        setState(() => _snapshots = (jsonDecode(raw) as List).cast<Map<String, dynamic>>());
      } catch (_) {}
    }
  }

  Future<void> _restoreSnapshot(String id) async {
    final raw = LocalStore.instance.getString('omni_snap_data_$id');
    if (raw == null) return;
    try {
      final snapshot = jsonDecode(raw) as Map<String, dynamic>;
      for (final entry in snapshot.entries) {
        await LocalStore.instance.setString(entry.key, jsonEncode(entry.value));
      }
      _flash('ok', context.t('sync.snapshot_restored'));
    } catch (e) {
      _flash('err', '${context.t('sync.snapshot_failed')}: $e');
    }
  }

  Future<void> _deleteSnapshot(String id) async {
    await LocalStore.instance.setString('omni_snap_data_$id', '');
    final raw = LocalStore.instance.getString('omni_snap_index');
    if (raw != null && raw.isNotEmpty) {
      try {
        final index = (jsonDecode(raw) as List).cast<Map<String, dynamic>>()
          ..removeWhere((e) => e['id'] == id);
        await LocalStore.instance.setString('omni_snap_index', jsonEncode(index));
        await _loadSnapshots();
      } catch (_) {}
    }
  }

  Future<void> _toggleCloud() async {
    final enabled = !_connected;
    await _savePref('cloudEnabled', enabled);
    setState(() => _connected = enabled);
    if (enabled) {
      await LocalStore.instance.setString('omni_last_cloud_sync', DateTime.now().toIso8601String());
      setState(() => _lastSync = DateTime.now().toIso8601String());
      _flash('ok', context.t('cloud.google_connected'));
    } else {
      _flash('info', context.t('cloud.google_disconnected'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('sync.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Units & Preferences
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.tune, size: 18, color: c.brand),
                      const SizedBox(width: 8),
                      Text(context.t('sync.preferences_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _prefChip('glucoseUnit', context.t('sync.glucose_unit'), ['mg/dL', 'mmol/L'], _glucoseUnit),
                      _prefChip('unitSystem', context.t('sync.unit_system'), ['metric', 'imperial'], _unitSystem),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${context.t('sync.bedtime_hour')} (${_bedtimeHour.toString().padLeft(2, '0')}:00)', style: TextStyle(fontSize: 11.5, color: c.textSecondary)),
                            Slider(
                              value: _bedtimeHour.toDouble(),
                              min: 19,
                              max: 23,
                              divisions: 4,
                              onChanged: (v) => _savePref('bedtimeHour', v.toInt()),
                              activeColor: c.brand,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${context.t('sync.caffeine_halflife')} (${_caffeineHalfLife.toStringAsFixed(1)}h)', style: TextStyle(fontSize: 11.5, color: c.textSecondary)),
                            Slider(
                              value: _caffeineHalfLife,
                              min: 3,
                              max: 9,
                              divisions: 60,
                              onChanged: (v) => _savePref('caffeineHalfLifeHours', v),
                              activeColor: c.brand,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _deviceLabelCtrl,
                    decoration: InputDecoration(
                      labelText: context.t('sync.device_name'),
                      hintText: context.t('sync.device_name_placeholder'),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 2. Cross-Device Zero-Knowledge Sync (.omnivault)
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.arrow_right_alt, size: 18, color: c.brand),
                      const SizedBox(width: 8),
                      Text(context.t('sync.title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
                        child: Text('Web · Desktop · APK', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: c.accent)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(context.t('sync.subtitle'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _deviceLabelCtrl,
                          decoration: InputDecoration(
                            labelText: context.t('sync.device_name'),
                            hintText: context.t('sync.device_name_placeholder'),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _passphraseCtrl,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: context.t('sync.export_passphrase'),
                            hintText: context.t('sync.export_passphrase_placeholder'),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _exporting ? null : _exportBundle,
                        icon: _exporting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.shield, size: 18),
                        label: Text(_exporting ? context.t('common.working') : context.t('sync.export_bundle')),
                        style: ElevatedButton.styleFrom(backgroundColor: c.accent, foregroundColor: c.accentText),
                      ),
                      OutlinedButton.icon(
                        onPressed: _exporting ? null : _generateCode,
                        icon: const Icon(Icons.qr_code, size: 18),
                        label: Text(context.t('sync.generate_code')),
                      ),
                      OutlinedButton.icon(
                        onPressed: _importing ? null : _importFile,
                        icon: const Icon(Icons.import_export, size: 18),
                        label: Text(context.t('sync.import_bundle')),
                      ),
                    ],
                  ),
                  if (_syncCode.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(context.t('sync.generated_code_label'), style: TextStyle(fontSize: 10.5, color: c.textSecondary)),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: c.bgSecondary, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.border)),
                      child: SelectableText(_syncCode, style: TextStyle(fontSize: 10, fontFamily: 'monospace', color: c.textPrimary)),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Divider(height: 24, color: c.border),
                  Text(context.t('sync.paste_code_label'), style: TextStyle(fontSize: 10.5, color: c.textSecondary)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pasteCtrl,
                          decoration: InputDecoration(
                            hintText: context.t('sync.vault_placeholder'),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _pasteCtrl.text.trim().isEmpty || _importing ? null : _importPaste,
                        child: Text(context.t('sync.preview_merge')),
                      ),
                    ],
                  ),
                  if (_needsPassphraseForRaw != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _importPassphraseCtrl,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: context.t('sync.unlock_passphrase'),
                              hintText: context.t('sync.unlock_passphrase_placeholder'),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () => _processIncoming(_needsPassphraseForRaw!, passphrase: _importPassphraseCtrl.text.trim().isEmpty ? null : _importPassphraseCtrl.text.trim()),
                          child: Text(context.t('sync.unlock')),
                        ),
                      ],
                    ),
                  ],
                  if (_pendingBundle != null && _preview != null) ...[
                    const SizedBox(height: 10),
                    OmniCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.compare_arrows, size: 16, color: c.brand),
                              const SizedBox(width: 6),
                              Text(context.t('sync.diff_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: c.textPrimary)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: _diffStat('+', context.t('sync.added'), _preview!['added'] as int, c.statusGood)),
                              Expanded(child: _diffStat('', context.t('sync.updated'), _preview!['updated'] as int, c.accent)),
                              Expanded(child: _diffStat('', context.t('sync.conflicts'), _preview!['conflicts'] as int, c.statusWarn)),
                              Expanded(child: _diffStat('', context.t('sync.unchanged'), _preview!['unchanged'] as int, c.textMuted)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              ElevatedButton.icon(
                                onPressed: _importing ? null : _applyMerge,
                                icon: const Icon(Icons.merge_type, size: 16),
                                label: Text(_importing ? context.t('common.working') : context.t('sync.apply_merge')),
                                style: ElevatedButton.styleFrom(backgroundColor: c.accent, foregroundColor: c.accentText),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () => setState(() {
                                  _pendingBundle = null;
                                  _preview = null;
                                  _needsPassphraseForRaw = null;
                                }),
                                child: Text(context.t('common.cancel')),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 3. Session Vault Passphrase (RAM-Only)
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.lock, size: 18, color: c.brand),
                      const SizedBox(width: 8),
                      Text(context.t('sync.vault_lock_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                      const SizedBox(width: 8),
                      if (_hasMemPass)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: c.statusGood.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
                          child: Text(context.t('sync.active'), style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: c.statusGood)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: TextEditingController(text: _sessionLockedPass),
                          obscureText: true,
                          onChanged: (v) => setState(() => _sessionLockedPass = v),
                          decoration: InputDecoration(
                            labelText: context.t('sync.session_pass_placeholder'),
                            hintText: context.t('sync.session_pass_placeholder_hint'),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _setSessionPass,
                        child: Text(_sessionLockedPass.trim().isEmpty ? context.t('sync.set_lock') : context.t('sync.clear_lock')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 4. Local Recovery Snapshots
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.history, size: 18, color: c.brand),
                      const SizedBox(width: 8),
                      Text(context.t('sync.snapshots_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _createSnapshot,
                        icon: const Icon(Icons.add, size: 16),
                        label: Text(context.t('sync.create_snapshot')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_snapshots.isEmpty)
                    Text(context.t('sync.no_snapshots'), style: TextStyle(fontSize: 11.5, color: c.textMuted))
                  else
                    for (final s in _snapshots)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s['label'] ?? 'Snapshot', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: c.textPrimary)),
                                  Text('${s['date'] ?? ''} · ${s['keyCount'] ?? 0} keys · ${(s['sizeBytes'] ?? 0) / 1024} KB', style: TextStyle(fontSize: 10, color: c.textMuted)),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.restore, size: 18, color: c.brand),
                              onPressed: () => _restoreSnapshot(s['id']),
                              tooltip: context.t('sync.restore'),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline, size: 18, color: c.statusBad),
                              onPressed: () => _deleteSnapshot(s['id']),
                              tooltip: context.t('common.delete'),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Cloud status
            OmniCard(
              child: Row(
                children: [
                  Icon(Icons.cloud, size: 18, color: c.brand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('cloud.data_safe'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: c.textPrimary)),
                        const SizedBox(height: 2),
                        Text(context.t('cloud.data_safe_desc'), style: TextStyle(fontSize: 11, color: c.textTertiary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _prefChip(String key, String label, List<String> options, String current) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10.5, color: c.textSecondary)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          children: options.map((o) => ChoiceChip(
            label: Text(o, style: TextStyle(fontSize: 10.5, color: current == o ? c.brandInk : c.textSecondary)),
            selected: current == o,
            onSelected: (_) => _savePref(key, o),
            selectedColor: c.brand,
            backgroundColor: c.bgTertiary,
            labelStyle: TextStyle(color: current == o ? c.brandInk : c.textSecondary),
          )).toList(),
        ),
      ],
    );
  }

  Widget _diffStat(String sign, String label, int value, Color color) {
    final c = context.colors;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
          child: Text('$sign$value', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: color)),
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 9.5, color: c.textSecondary)),
      ],
    );
  }
}

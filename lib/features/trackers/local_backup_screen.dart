import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/services/data_portability.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kBackupIndexKey = 'omni_backup_index';
const _kAutoBackupKey = 'omni_auto_backup';

class _BackupMeta {
  final String id;
  final String name;
  final DateTime createdAt;
  final int size;
  const _BackupMeta({required this.id, required this.name, required this.createdAt, this.size = 0});

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'size': size,
      };

  factory _BackupMeta.fromJson(Map<String, dynamic> j) => _BackupMeta(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Backup',
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
        size: (j['size'] as num?)?.toInt() ?? 0,
      );
}

class LocalBackupScreen extends StatefulWidget {
  const LocalBackupScreen({super.key});

  @override
  State<LocalBackupScreen> createState() => _LocalBackupScreenState();
}

class _LocalBackupScreenState extends State<LocalBackupScreen> {
  List<_BackupMeta> _backups = [];
  bool _loaded = false;
  bool _working = false;
  int _interval = 0;
  String? _lastAuto;
  final _nameController = TextEditingController();
  final _importController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _importController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getString(_kBackupIndexKey);
    var list = <_BackupMeta>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        list = (jsonDecode(raw) as List).map((e) => _BackupMeta.fromJson(e as Map<String, dynamic>)).toList();
      } catch (_) {}
    }
    var lastAuto = LocalStore.instance.getString(kAutoLastKey);
    final autoRaw = LocalStore.instance.getString(_kAutoBackupKey);
    if (lastAuto == null && autoRaw != null) lastAuto = 'present';
    setState(() {
      _backups = list..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _interval = autoBackupIntervalMinutes();
      _lastAuto = lastAuto;
      _loaded = true;
    });
  }

  Future<void> _saveIndex() => LocalStore.instance.setString(_kBackupIndexKey, jsonEncode(_backups.map((b) => b.toJson()).toList()));

  String _backupKey(String id) => 'omni_backup_data_$id';

  Future<void> _createBackup(String name) async {
    setState(() => _working = true);
    final snapshot = <String, dynamic>{};
    for (final key in kAllStorageKeys) {
      final raw = LocalStore.instance.getString(key);
      if (raw == null || raw.isEmpty) continue;
      try {
        snapshot[key] = jsonDecode(raw);
      } catch (_) {
        snapshot[key] = raw;
      }
    }
    final payload = jsonEncode(snapshot);
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    await LocalStore.instance.setString(_backupKey(id), payload);
    final label = name.trim().isEmpty ? context.t('backup.default_name').replaceAll('{date}', DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())) : name.trim();
    setState(() {
      _backups.insert(0, _BackupMeta(id: id, name: label, createdAt: DateTime.now(), size: payload.length));
      _working = false;
    });
    await _saveIndex();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('backup.create_success').replaceAll('{name}', label))),
      );
    }
  }

  Future<void> _restoreBackup(_BackupMeta meta) async {
    final raw = LocalStore.instance.getString(_backupKey(meta.id));
    if (raw == null) return;
    try {
      final snapshot = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      await applySnapshot(snapshot);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('backup.restore_success').replaceAll('{name}', meta.name))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('backup.restore_failed'))));
      }
    }
  }

  Future<void> _deleteBackup(String id) async {
    await LocalStore.instance.setString(_backupKey(id), '');
    setState(() => _backups.removeWhere((b) => b.id == id));
    await _saveIndex();
  }

  Future<void> _confirmRestore(_BackupMeta meta) async {
    final c = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(context.t('backup.restore')),
        content: Text(context.t('backup.restore_confirm').replaceAll('{name}', meta.name)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(context.t('common.cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(context.t('backup.restore'))),
        ],
      ),
    );
    if (confirmed == true) await _restoreBackup(meta);
  }

  Future<void> _confirmDelete(_BackupMeta meta) async {
    final c = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(context.t('backup.delete')),
        content: Text(context.t('backup.delete_confirm').replaceAll('{name}', meta.name)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(context.t('common.cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(context.t('backup.delete'))),
        ],
      ),
    );
    if (confirmed == true) {
      await _deleteBackup(meta.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('backup.delete_success').replaceAll('{name}', meta.name))),
        );
      }
    }
  }

  Future<void> _exportLatest() async {
    if (_backups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('backup.no_backups_to_export'))));
      return;
    }
    final latest = _backups.first;
    final raw = LocalStore.instance.getString(_backupKey(latest.id));
    if (raw == null) return;
    final bytes = utf8.encode(raw);
    await shareBytes('omni_backup_${DateFormat('yyyy-MM-dd_HHmm').format(latest.createdAt)}.json', Uint8List.fromList(bytes), 'application/json');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('backup.export_success').replaceAll('{name}', latest.name))),
      );
    }
  }

  Future<void> _exportAuto() async {
    final raw = LocalStore.instance.getString(_kAutoBackupKey);
    if (raw == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('backup.no_backups_to_export'))));
      return;
    }
    final bytes = utf8.encode(raw);
    await shareBytes('omni_auto_backup_${DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now())}.json', Uint8List.fromList(bytes), 'application/json');
  }

  Future<void> _importFromFile() async {
    try {
      final data = await pickJsonFile();
      if (data == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('backup.import_failed').replaceAll('{error}', context.t('common.error')))));
        return;
      }
      await importFromJsonMap(data);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('backup.import_success'))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('backup.import_failed').replaceAll('{error}', '$e'))));
    }
  }

  Future<void> _importFromText() async {
    final text = _importController.text.trim();
    if (text.isEmpty) return;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) throw FormatException('Invalid backup');
      await importFromJsonMap(Map<String, dynamic>.from(decoded));
      _importController.clear();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('backup.import_success'))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('backup.import_failed').replaceAll('{error}', '$e'))));
    }
  }

  Future<void> _setInterval(int minutes) async {
    await setAutoBackupInterval(minutes);
    setState(() => _interval = minutes);
    if (minutes > 0) await runAutoBackupIfDue();
    await _load();
  }

  String _fmtDate(DateTime d) => DateFormat('yyyy-MM-dd HH:mm').format(d);
  String _fmtSize(int bytes) => bytes > 1024 ? '${(bytes / 1024).toStringAsFixed(1)} KB' : '$bytes B';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final presets = <int, String>{
      0: context.t('common.off'),
      15: context.t('backup.every_15'),
      30: context.t('backup.every_30'),
      60: context.t('backup.every_hour'),
      360: context.t('backup.every_6h'),
      720: context.t('backup.every_12h'),
      1440: context.t('backup.daily'),
    };
    final totalSize = _backups.fold<int>(0, (s, b) => s + b.size);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('backup.local_title'), style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(context.t('backup.auto_note'), style: TextStyle(color: c.textTertiary, fontSize: 12.5)),
                ],
              ),
            ),
            IconButton(
              tooltip: context.t('common.refresh'),
              icon: Icon(Icons.refresh, color: c.brand),
              onPressed: _load,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _StatBox(label: context.t('backup.total_backups'), value: '${_backups.length}')),
            const SizedBox(width: 8),
            Expanded(child: _StatBox(label: context.t('backup.total_size'), value: _fmtSize(totalSize))),
            const SizedBox(width: 8),
            Expanded(child: _StatBox(label: context.t('backup.last_backup'), value: _lastAuto == null ? context.t('backup.never') : _fmtDate(DateTime.fromMillisecondsSinceEpoch(int.tryParse(_lastAuto!) ?? DateTime.now().millisecondsSinceEpoch)))),
          ],
        ),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.schedule, size: 16, color: c.brand),
                  const SizedBox(width: 6),
                  Text(context.t('backup.auto_backup'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in presets.entries)
                    ChoiceChip(
                      label: Text(e.value, style: const TextStyle(fontSize: 11.5)),
                      selected: _interval == e.key,
                      onSelected: (_) => _setInterval(e.key),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _interval == e.key ? c.brandInk : c.textSecondary),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${context.t('backup.last_backup')}: ${_lastAuto == null ? context.t('backup.never') : _fmtDate(DateTime.fromMillisecondsSinceEpoch(int.tryParse(_lastAuto!) ?? 0))}',
                      style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                    ),
                  ),
                  TextButton(
                    onPressed: _interval > 0 ? () async { await runAutoBackupIfDue(); await _load(); } : null,
                    child: Text(context.t('backup.export_latest')),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('backup.create_backup'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
              const SizedBox(height: 10),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  hintText: context.t('backup.backup_name'),
                  isDense: true,
                  filled: true,
                  fillColor: c.bgSecondary,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _working ? null : () => _createBackup(_nameController.text),
                  icon: const Icon(Icons.save_outlined, size: 16),
                  label: Text(context.t('backup.create')),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(onPressed: _exportLatest, icon: const Icon(Icons.file_download_outlined, size: 16), label: Text(context.t('backup.export_latest'))),
            OutlinedButton.icon(onPressed: _exportAuto, icon: const Icon(Icons.cloud_download_outlined, size: 16), label: Text(context.t('backup.export'))),
            OutlinedButton.icon(onPressed: _importFromFile, icon: const Icon(Icons.file_upload_outlined, size: 16), label: Text(context.t('backup.import'))),
          ],
        ),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('backup.import_text'), style: TextStyle(fontSize: 12, color: c.textSecondary)),
              const SizedBox(height: 8),
              TextField(
                controller: _importController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: context.t('cloud.import_hint'),
                  isDense: true,
                  filled: true,
                  fillColor: c.bgSecondary,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(onPressed: _importFromText, child: Text(context.t('backup.import'))),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(context.t('backup.backup_history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_backups.isEmpty)
          OmniCard(child: Text(context.t('backup.no_backups'), style: TextStyle(fontSize: 12.5, color: c.textMuted)))
        else
          for (final b in _backups)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OmniCard(
                child: Row(
                  children: [
                    Icon(Icons.inventory_2_outlined, size: 18, color: c.brand),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                          Text('${_fmtDate(b.createdAt)} · ${_fmtSize(b.size)}', style: TextStyle(fontSize: 11, color: c.textTertiary)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: context.t('backup.restore'),
                      icon: Icon(Icons.restore, size: 18, color: c.brand),
                      onPressed: () => _confirmRestore(b),
                    ),
                    IconButton(
                      tooltip: context.t('backup.delete'),
                      icon: Icon(Icons.delete_outline, size: 18, color: c.statusBad),
                      onPressed: () => _confirmDelete(b),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  const _StatBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.bgSecondary, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: c.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

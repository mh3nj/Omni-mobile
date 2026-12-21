import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kBackupIndexKey = 'omni_backup_index';

/// Every tracker's storage key, in one place, so backup/restore has a
/// single source of truth for "everything the app knows." All of them
/// are stored as plain strings under the hood (list-backed trackers
/// just JSON-encode into a string too — see [LocalStore.setList]), so
/// backing up is a uniform read-all / write-back operation with no
/// special-casing per tracker.
const List<String> kAllTrackerKeys = [
  'omni_glucose', 'omni_water', 'omni_bp', 'omni_sleep', 'omni_weight', 'omni_height_cm',
  'omni_activity', 'omni_dental', 'omni_liver_logs', 'omni_liver_alcohol_free_days',
  'omni_intestines', 'omni_food', 'omni_nails', 'omni_bladder', 'omni_skin',
  'omni_vision', 'omni_hearing', 'omni_reproductive_cycles',
  'omni_spleen', 'omni_gallbladder', 'omni_lungs', 'omni_small_intestine', 'omni_large_intestine',
  'omni_habits', 'omni_caffeine', 'omni_salt_sugar', 'omni_hygiene', 'omni_barber',
  'omni_forgetfulness', 'omni_stress_sessions', 'omni_hand_therapy', 'omni_hair_checks',
  'omni_bone_cracking',
  'omni_readings', 'omni_writings', 'omni_fun_activities', 'omni_social_interactions',
  'omni_pills', 'omni_doctor_appointments', 'omni_lab_results', 'omni_insulin',
  'omni_foot_diary', 'omni_voice_log', 'omni_notifications_read',
  'omni_ai_chats', 'omni_ai_settings', 'omni_user_name',
];

class _BackupMeta {
  final String id;
  final String name;
  final DateTime createdAt;
  const _BackupMeta({required this.id, required this.name, required this.createdAt});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'createdAt': createdAt.toIso8601String()};
  factory _BackupMeta.fromJson(Map<String, dynamic> j) =>
      _BackupMeta(id: j['id'] as String, name: j['name'] as String, createdAt: DateTime.parse(j['createdAt'] as String));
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

  @override
  void initState() {
    super.initState();
    _load();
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
    setState(() {
      _backups = list..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _loaded = true;
    });
  }

  Future<void> _saveIndex() => LocalStore.instance.setString(_kBackupIndexKey, jsonEncode(_backups.map((b) => b.toJson()).toList()));

  Future<void> _createBackup(String name) async {
    setState(() => _working = true);
    final snapshot = <String, String?>{};
    for (final key in kAllTrackerKeys) {
      snapshot[key] = LocalStore.instance.getString(key);
    }
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    await LocalStore.instance.setString('omni_backup_data_$id', jsonEncode(snapshot));
    setState(() {
      _backups.insert(0, _BackupMeta(id: id, name: name, createdAt: DateTime.now()));
      _working = false;
    });
    await _saveIndex();
  }

  Future<void> _restoreBackup(_BackupMeta meta) async {
    final raw = LocalStore.instance.getString('omni_backup_data_${meta.id}');
    if (raw == null) return;
    final snapshot = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    for (final entry in snapshot.entries) {
      final value = entry.value;
      if (value is String) {
        await LocalStore.instance.setString(entry.key, value);
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('backup.restore'))));
    }
  }

  Future<void> _deleteBackup(String id) async {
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
        content: Text(context.t('backup.confirm_restore')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(context.t('common.cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(context.t('backup.restore'))),
        ],
      ),
    );
    if (confirmed == true) await _restoreBackup(meta);
  }

  void _openCreateSheet() {
    final controller = TextEditingController(text: DateFormat('MMM d, y · HH:mm').format(DateTime.now()));
    final c = context.colors;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('backup.create_backup'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 14),
              TextField(controller: controller, autofocus: true, decoration: InputDecoration(labelText: context.t('backup.backup_name'))),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final name = controller.text.trim();
                    if (name.isEmpty) return;
                    Navigator.of(ctx).pop();
                    await _createBackup(name);
                  },
                  child: Text(context.t('backup.create')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('backup.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('backup.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _working ? null : _openCreateSheet,
                icon: _working ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add, size: 18),
                label: Text(context.t('backup.create_backup')),
              ),
            ),
            const SizedBox(height: 22),
            Text(context.t('backup.backup_history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            const SizedBox(height: 10),
            if (_backups.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(child: Text(context.t('backup.no_backups'), style: TextStyle(color: c.textMuted))),
              )
            else
              for (final b in _backups)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(11)),
                          child: Icon(Icons.save_outlined, size: 17, color: c.brand),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                              Text(DateFormat('MMM d, y · HH:mm').format(b.createdAt), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.restore, size: 18, color: c.brand), onPressed: () => _confirmRestore(b)),
                        IconButton(icon: Icon(Icons.delete_outline, size: 18, color: c.textMuted), onPressed: () => _deleteBackup(b.id)),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

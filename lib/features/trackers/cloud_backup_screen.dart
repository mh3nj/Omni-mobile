import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/services/data_portability.dart';
import '../../core/services/google_drive_service.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

class CloudBackupScreen extends StatefulWidget {
  const CloudBackupScreen({super.key});

  @override
  State<CloudBackupScreen> createState() => _CloudBackupScreenState();
}

class _CloudBackupScreenState extends State<CloudBackupScreen> {
  final _drive = GoogleDriveService();
  final _clientId = TextEditingController();
  final _email = TextEditingController();
  final _paste = TextEditingController();
  List<DriveBackupFile> _files = [];
  bool _loaded = false;
  bool _connecting = false;
  bool _syncing = false;
  bool _sending = false;
  bool _connected = false;
  bool _autoSync = false;
  int _syncInterval = 60;
  String? _lastSync;
  String? _lastAutoSync;
  Timer? _autoTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _clientId.dispose();
    _email.dispose();
    _paste.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    _clientId.text = LocalStore.instance.getString('omni_google_client_id') ?? '';
    _lastSync = LocalStore.instance.getString('omni_last_cloud_sync');
    final email = LocalStore.instance.getString('omni_backup_email');
    if (email != null) _email.text = email;
    final autoRaw = LocalStore.instance.getString('omni_auto_sync');
    if (autoRaw != null) _autoSync = autoRaw == 'true';
    final intRaw = LocalStore.instance.getString('omni_sync_interval');
    if (intRaw != null) _syncInterval = int.tryParse(intRaw) ?? 60;
    _lastAutoSync = LocalStore.instance.getString('omni_last_auto_sync');
    _startAutoTimer();
    if (mounted) setState(() => _loaded = true);
  }

  void _startAutoTimer() {
    _autoTimer?.cancel();
    if (_autoSync && _syncInterval > 0) {
      _autoTimer = Timer.periodic(Duration(minutes: _syncInterval), (_) async {
        await _autoSyncNow();
      });
    }
  }

  Future<void> _autoSyncNow() async {
    if (!_connected) return;
    try {
      await _syncNow();
      await LocalStore.instance.setString('omni_last_auto_sync', DateTime.now().toIso8601String());
      if (mounted) setState(() => _lastAutoSync = DateTime.now().toIso8601String());
    } catch (_) {}
  }

  Future<void> _saveLastSync() async {
    final now = DateTime.now().toIso8601String();
    await LocalStore.instance.setString('omni_last_cloud_sync', now);
    if (mounted) setState(() => _lastSync = now);
  }

  Future<void> _setAutoSync(bool value) async {
    setState(() => _autoSync = value);
    await LocalStore.instance.setString('omni_auto_sync', value ? 'true' : 'false');
    _startAutoTimer();
  }

  Future<void> _setSyncInterval(int minutes) async {
    setState(() => _syncInterval = minutes);
    await LocalStore.instance.setString('omni_sync_interval', '$minutes');
    _startAutoTimer();
  }

  Future<void> _connect() async {
    final cid = _clientId.text.trim();
    if (cid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_need_client_id'))));
      return;
    }
    await LocalStore.instance.setString('omni_google_client_id', cid);
    setState(() => _connecting = true);
    try {
      await _drive.connect(cid);
      if (!mounted) return;
      setState(() {
        _connected = true;
        _connecting = false;
      });
      await LocalStore.instance.setString('omni_cloud_config', jsonEncode({'clientId': cid, 'email': _drive.email ?? '', 'enabled': true, 'lastSync': DateTime.now().toIso8601String()}));
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_connected'))));
    } catch (_) {
      if (mounted) {
        setState(() {
          _connecting = false;
          _connected = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_failed'))));
      }
    }
  }

  Future<void> _disconnect() async {
    await _drive.disconnect();
    await LocalStore.instance.setString('omni_cloud_config', jsonEncode({'clientId': _clientId.text.trim(), 'enabled': false}));
    if (mounted) {
      setState(() {
        _connected = false;
        _files = [];
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_disconnected'))));
    }
  }

  Future<void> _refresh() async {
    if (!_connected) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_need_connect'))));
      return;
    }
    try {
      final files = await _drive.listBackups();
      if (mounted) setState(() => _files = files);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_failed'))));
    }
  }

  Future<void> _syncNow() async {
    if (!_connected) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_need_connect'))));
      return;
    }
    setState(() => _syncing = true);
    try {
      final data = exportOmniData();
      final name = 'omni_backup_${DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now())}.json';
      await _drive.uploadBackup(name, const JsonEncoder.withIndent('  ').convert(data));
      await _saveLastSync();
      final files = await _drive.listBackups();
      if (mounted) {
        setState(() {
          _files = files;
          _syncing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.sync_success'))));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _syncing = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_failed'))));
      }
    }
  }

  Future<void> _restoreFile(DriveBackupFile f) async {
    final c = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(context.t('backup.restore')),
        content: Text(context.t('cloud.restore_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(context.t('common.cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(context.t('backup.restore'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final raw = await _drive.downloadBackup(f.id);
      final decoded = jsonDecode(raw);
      if (decoded is! Map) throw Exception('Invalid backup');
      await importFromJsonMap(Map<String, dynamic>.from(decoded));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.import_success'))));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.import_error'))));
    }
  }

  Future<void> _deleteFile(DriveBackupFile f) async {
    try {
      await _drive.deleteBackup(f.id);
      if (mounted) {
        setState(() => _files.removeWhere((x) => x.id == f.id));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_deleted'))));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_failed'))));
    }
  }

  Future<void> _exportFile() async {
    await exportToFile(context, format: 'json');
  }

  Future<void> _exportSnapshot() async {
    final snapshot = buildSnapshot();
    final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(snapshot)));
    await shareBytes('omni_full_backup_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.json', bytes, 'application/json');
  }

  Future<void> _importFile() async {
    final data = await pickJsonFile();
    if (data == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.import_error'))));
      return;
    }
    try {
      await importFromJsonMap(data);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.import_success'))));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.import_error'))));
    }
  }

  Future<void> _importPaste() async {
    final text = _paste.text.trim();
    if (text.isEmpty) return;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) throw Exception('Invalid');
      await importFromJsonMap(Map<String, dynamic>.from(decoded));
      _paste.clear();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.import_success'))));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.import_error'))));
    }
  }

  Future<void> _copySnapshot() async {
    final snapshot = buildSnapshot();
    await Clipboard.setData(ClipboardData(text: jsonEncode(snapshot)));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.copied'))));
  }

  Future<void> _sendEmail() async {
    final addr = _email.text.trim();
    if (addr.isEmpty) return;
    setState(() => _sending = true);
    try {
      await LocalStore.instance.setString('omni_backup_email', addr);
      final snapshot = buildSnapshot();
      final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(snapshot)));
      final name = 'omni_backup_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.json';
      await shareBytes(name, bytes, 'application/json');
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.google_failed'))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _fmtDate(DateTime? d) => d == null ? '—' : DateFormat('yyyy-MM-dd HH:mm').format(d.toLocal());

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.t('cloud.title'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(context.t('cloud.data_safe_desc'), style: TextStyle(color: c.textTertiary, fontSize: 12.5)),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.cloud_outlined, size: 18, color: c.brand),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.t('cloud.google_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary))),
                  if (_connected) Icon(Icons.check_circle, size: 16, color: c.statusGood),
                ],
              ),
              const SizedBox(height: 6),
              Text(context.t('cloud.google_desc'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
              const SizedBox(height: 10),
              TextField(
                controller: _clientId,
                enabled: !_connected,
                decoration: InputDecoration(
                  labelText: context.t('cloud.google_client_id'),
                  hintText: context.t('cloud.google_client_id_placeholder'),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 6),
              Text('${context.t('cloud.google_how')} console.cloud.google.com', style: TextStyle(fontSize: 10.5, color: c.textMuted)),
              const SizedBox(height: 10),
              if (!_connected)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _connecting ? null : _connect,
                    icon: const Icon(Icons.login, size: 16),
                    label: Text(_connecting ? context.t('cloud.google_connecting') : context.t('cloud.google_connect')),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _syncing ? null : _syncNow,
                        icon: const Icon(Icons.sync, size: 16),
                        label: Text(_syncing ? context.t('cloud.syncing') : context.t('cloud.sync_now')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: Text(context.t('cloud.refresh')),
                    ),
                    const SizedBox(width: 8),
                    TextButton(onPressed: _disconnect, child: Text(context.t('cloud.google_disconnect'))),
                  ],
                ),
              if (_lastSync != null) ...[
                const SizedBox(height: 8),
                Text('${context.t('cloud.last_sync')}: ${_fmtDate(DateTime.tryParse(_lastSync!))}', style: TextStyle(fontSize: 11, color: c.textMuted)),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Switch(
                    value: _autoSync,
                    onChanged: _setAutoSync,
                    activeColor: c.brand,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('cloud.auto_sync'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: c.textPrimary)),
                        Text(_autoSync ? context.t('cloud.auto_sync_on') : context.t('cloud.auto_sync_off'), style: TextStyle(fontSize: 10.5, color: c.textMuted)),
                      ],
                    ),
                  ),
                  if (_autoSync) ...[
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('cloud.sync_interval'), style: TextStyle(fontSize: 10.5, color: c.textSecondary)),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          children: [15, 30, 60, 120, 240].map((m) => ChoiceChip(
                            label: Text('${m}m', style: TextStyle(fontSize: 10, color: _syncInterval == m ? c.brandInk : c.textSecondary)),
                            selected: _syncInterval == m,
                            onSelected: _autoSync ? (_) => _setSyncInterval(m) : null,
                            selectedColor: c.brand,
                            backgroundColor: c.bgTertiary,
                          )).toList(),
                        ),
                      ],
                    ),
                  ],
                  if (_lastAutoSync != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text('${context.t('cloud.last_auto_sync')}: ${_fmtDate(DateTime.tryParse(_lastAutoSync!))}', style: TextStyle(fontSize: 10, color: c.textMuted)),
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
              Row(
                children: [
                  Icon(Icons.folder_open, size: 18, color: c.brand),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.t('cloud.google_backups'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary))),
                  IconButton(icon: Icon(Icons.refresh, size: 18, color: c.brand), onPressed: _refresh),
                ],
              ),
              if (_files.isEmpty)
                Text(context.t('cloud.google_no_backups'), style: TextStyle(fontSize: 12, color: c.textMuted))
              else
                for (final f in _files)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Icon(Icons.description_outlined, size: 16, color: c.textTertiary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(f.name, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textPrimary)),
                              Text(_fmtDate(f.createdAt), style: TextStyle(fontSize: 10.5, color: c.textMuted)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.restore, size: 18, color: c.brand), onPressed: () => _restoreFile(f)),
                        IconButton(icon: Icon(Icons.delete_outline, size: 18, color: c.statusBad), onPressed: () => _deleteFile(f)),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('cloud.export'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
              const SizedBox(height: 4),
              Text(context.t('cloud.export_desc'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(onPressed: _exportSnapshot, icon: const Icon(Icons.download_outlined, size: 16), label: Text(context.t('cloud.download'))),
                  OutlinedButton.icon(onPressed: _exportFile, icon: const Icon(Icons.file_download_outlined, size: 16), label: Text(context.t('settings.export_json'))),
                  OutlinedButton.icon(onPressed: _copySnapshot, icon: const Icon(Icons.copy_outlined, size: 16), label: Text(context.t('cloud.export'))),
                ],
              ),
              const Divider(height: 24),
              Text(context.t('cloud.import'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
              const SizedBox(height: 4),
              Text(context.t('cloud.import_desc'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(onPressed: _importFile, icon: const Icon(Icons.upload_file_outlined, size: 16), label: Text(context.t('cloud.import'))),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _paste,
                maxLines: 3,
                decoration: InputDecoration(hintText: context.t('cloud.import_hint'), isDense: true),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(onPressed: _importPaste, child: Text(context.t('cloud.import'))),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.mail_outline, size: 18, color: c.brand),
                  const SizedBox(width: 8),
                  Text(context.t('cloud.email_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                ],
              ),
              const SizedBox(height: 4),
              Text(context.t('cloud.email_desc'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(hintText: context.t('cloud.email_placeholder'), isDense: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _sending ? null : _sendEmail,
                    child: Text(_sending ? context.t('cloud.email_sending') : context.t('cloud.email_send')),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OmniCard(
          child: Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 20, color: c.statusGood),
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
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/services/android_integration.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import '../health/health_connect_service.dart';

/// Health Connect settings: granular permissions with rationale, configurable
/// mapping to Omni tracker templates, and incremental sync status.
class HealthConnectScreen extends StatefulWidget {
  const HealthConnectScreen({super.key});

  @override
  State<HealthConnectScreen> createState() => _HealthConnectScreenState();
}

class _HealthConnectScreenState extends State<HealthConnectScreen> {
  final _service = HealthConnectService.instance;
  String _status = 'unsupported';
  List<String> _granted = const [];
  Map<String, String> _mapping = Map<String, String>.from(HealthIngestor.defaultMapping);
  Map<String, dynamic> _syncState = {};
  bool _busy = false;
  String? _result;

  @override
  void initState() {
    super.initState();
    _mapping = _service.loadMapping();
    _load();
  }

  Future<void> _load() async {
    final status = await AndroidIntegration.healthStatus();
    final granted = await AndroidIntegration.healthGranted();
    if (!mounted) return;
    setState(() {
      _status = (status['status'] ?? 'unavailable').toString();
      _granted = granted;
      _syncState = _service.loadSyncState();
      _mapping = _service.loadMapping();
    });
  }

  Future<void> _connect() async {
    if (_busy) return;
    setState(() => _busy = true);
    final granted = await AndroidIntegration.requestHealthPermissions();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _granted = granted;
      _result = granted.isEmpty ? null : context.t('health.connected');
    });
    if (granted.isEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('health.permission_denied'))),
      );
    }
  }

  Future<void> _sync({required bool full}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    final report = await _service.sync(full: full);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _syncState = _service.loadSyncState();
      _result = report.ok
          ? context.t('health.sync_result', {
              'added': '${report.added}',
              'updated': '${report.updated}',
              'removed': '${report.removed}',
            })
          : context.t('health.sync_error', {'error': report.error ?? ''});
    });
  }

  Future<void> _setMapping(String type, String target) async {
    final updated = Map<String, String>.from(_mapping)..[type] = target;
    await _service.saveMapping(updated);
    if (!mounted) return;
    setState(() => _mapping = updated);
  }

  String _statusText(BuildContext context) {
    switch (_status) {
      case 'available':
        return context.t('health.status_available');
      case 'update_required':
        return context.t('health.status_update_required');
      case 'unsupported':
        return context.t('health.status_unsupported');
      default:
        return context.t('health.status_unavailable');
    }
  }

  String _targetLabel(BuildContext context, String target, {bool includeOff = false}) {
    if (target == 'off') return context.t('health.map_off');
    switch (target) {
      case 'omni_water':
        return context.t('health.target_water');
      case 'omni_sleep':
        return context.t('health.target_sleep');
      case 'omni_weight':
        return context.t('health.target_weight');
      case 'omni_activity':
        return context.t('health.target_activity');
      case 'omni_glucose':
        return context.t('health.target_glucose');
      default:
        return includeOff ? context.t('health.map_off') : target;
    }
  }

  String _typeLabel(BuildContext context, String type) {
    switch (type) {
      case 'steps':
        return context.t('health.type_steps');
      case 'hydration':
        return context.t('health.type_hydration');
      case 'sleep':
        return context.t('health.type_sleep');
      case 'weight':
        return context.t('health.type_weight');
      case 'glucose':
        return context.t('health.type_glucose');
      default:
        return type;
    }
  }

  String _lastSyncText(BuildContext context) {
    final raw = _syncState['lastSyncAt']?.toString() ?? '';
    if (raw.isEmpty) return context.t('health.never_synced');
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return context.t('health.never_synced');
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp = '${parsed.year}-${two(parsed.month)}-${two(parsed.day)} ${two(parsed.hour)}:${two(parsed.minute)}';
    return context.t('health.last_sync', {'time': stamp});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final supported = AndroidIntegration.isSupported && _status != 'unsupported';
    final available = _status == 'available';
    final canSync = available && _granted.isNotEmpty && !_busy;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('health.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            context.t('health.desc'),
            style: TextStyle(fontSize: 12.5, color: c.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 14),
          OmniCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.health_and_safety_outlined, size: 18, color: c.brand),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusText(context),
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _granted.isEmpty
                      ? context.t('health.permissions_missing')
                      : context.t('health.permissions_granted'),
                  style: TextStyle(
                    fontSize: 12,
                    color: _granted.isEmpty ? c.textMuted : c.brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                if (supported && available)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _connect,
                      icon: const Icon(Icons.link, size: 18),
                      label: Text(context.t('health.connect')),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  _lastSyncText(context),
                  style: TextStyle(fontSize: 11.5, color: c.textMuted),
                ),
                if (_result != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _result!,
                    style: TextStyle(fontSize: 11.5, color: c.textSecondary, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (supported && available) ... [
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: canSync ? () => _sync(full: false) : null,
                    icon: _busy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.sync, size: 18),
                    label: Text(_busy ? context.t('health.syncing') : context.t('health.sync_now')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: canSync ? () => _sync(full: true) : null,
                    child: Text(context.t('health.sync_full')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              context.t('health.mapping_title'),
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary),
            ),
            const SizedBox(height: 6),
            Text(
              context.t('health.mapping_desc'),
              style: TextStyle(fontSize: 11.5, color: c.textMuted, height: 1.4),
            ),
            const SizedBox(height: 10),
            OmniCard(
              child: Column(
                children: [
                  for (var i = 0; i < HealthIngestor.recordTypes.length; i++) ...[
                    if (i > 0) Divider(height: 18, color: c.border),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _typeLabel(context, HealthIngestor.recordTypes[i]),
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary),
                          ),
                        ),
                        DropdownButton<String>(
                          value: _mapping[HealthIngestor.recordTypes[i]] ?? 'off',
                          dropdownColor: c.surface,
                          style: TextStyle(fontSize: 12, color: c.textPrimary),
                          items: [
                            DropdownMenuItem<String>(
                              value: 'off',
                              child: Text(_targetLabel(context, 'off', includeOff: true)),
                            ),
                            for (final target in HealthIngestor.templateKeys)
                              DropdownMenuItem<String>(
                                value: target,
                                child: Text(_targetLabel(context, target)),
                              ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            _setMapping(HealthIngestor.recordTypes[i], value);
                          },
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

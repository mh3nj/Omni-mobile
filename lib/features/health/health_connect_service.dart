import 'dart:convert';

import '../../core/services/android_integration.dart';
import '../../core/services/data_portability.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/omni_data.dart';

/// Pure, testable Health Connect ingestion: deduplication by
/// `(external_source, external_record_id)` and HLC conflict resolution.
///
/// Storage keys:
/// - `omni_health_ingest_v1`: dedup map keyed `source|recordId`.
/// - `omni_health_mapping`: record type to Omni template key.
/// - `omni_health_sync_state`: incremental changes token and last sync stats.
class HealthIngestor {
  HealthIngestor._();

  static const List<String> recordTypes = ['steps', 'hydration', 'sleep', 'weight', 'glucose'];

  static const Map<String, String> defaultMapping = {
    'steps': 'omni_activity',
    'hydration': 'omni_water',
    'sleep': 'omni_sleep',
    'weight': 'omni_weight',
    'glucose': 'omni_glucose',
  };

  static const List<String> templateKeys = [
    'omni_activity',
    'omni_water',
    'omni_sleep',
    'omni_weight',
    'omni_glucose',
  ];

  /// Hybrid logical clock stamp `millis:source`, zero padded for ordering.
  static String hlc(int millis, String source) => '${millis.toString().padLeft(15, '0')}:$source';

  /// Compares two HLC stamps. Returns >0 if [a] is newer than [b].
  static int compareHlc(String a, String b) {
    final pa = a.split(':');
    final pb = b.split(':');
    final ma = int.tryParse(pa.isNotEmpty ? pa[0] : '') ?? 0;
    final mb = int.tryParse(pb.isNotEmpty ? pb[0] : '') ?? 0;
    if (ma != mb) return ma.compareTo(mb);
    final sa = pa.length > 1 ? pa.sublist(1).join(':') : '';
    final sb = pb.length > 1 ? pb.sublist(1).join(':') : '';
    return sa.compareTo(sb);
  }

  static String dedupKey(String source, String recordId) => '$source|$recordId';

  static String entryId(String source, String recordId) {
    final safeSource = source.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
    return 'hc_${safeSource}_$recordId';
  }

  /// Applies one Health Connect record. Returns `added`, `updated` or `skipped`.
  static String applyUpsert(
    Map<String, dynamic> record, {
    required Map<String, String> mapping,
    required Map<String, dynamic> dedup,
    required Map<String, List<Map<String, dynamic>>> collections,
  }) {
    final type = (record['type'] ?? '').toString();
    final recordId = (record['id'] ?? '').toString();
    final source = (record['source'] ?? '').toString();
    if (type.isEmpty || recordId.isEmpty || source.isEmpty) return 'skipped';
    final target = mapping[type];
    if (target == null || target.isEmpty || target == 'off') return 'skipped';
    final value = (record['value'] is num)
        ? (record['value'] as num).toDouble()
        : double.tryParse('${record['value']}') ?? 0;
    if (value <= 0) return 'skipped';
    final startMs = (record['start'] is num) ? (record['start'] as num).toInt() : 0;
    if (startMs <= 0) return 'skipped';
    final modifiedMs = (record['modified'] is num) ? (record['modified'] as num).toInt() : startMs;

    final key = dedupKey(source, recordId);
    final stamp = hlc(modifiedMs <= 0 ? startMs : modifiedMs, source);
    final entryKey = entryId(source, recordId);
    final collection = collections.putIfAbsent(target, () => <Map<String, dynamic>>[]);
    final existingIndex = collection.indexWhere((e) => e['id'] == entryKey);
    final prior = dedup[key];
    final priorHlc = prior is Map ? prior['hlc']?.toString() : null;

    if (priorHlc != null && compareHlc(priorHlc, stamp) >= 0 && existingIndex >= 0) {
      return 'skipped';
    }

    final entry = _buildEntry(
      type: type,
      target: target,
      record: record,
      source: source,
      recordId: recordId,
      entryKey: entryKey,
      value: value,
      startMs: startMs,
      modifiedMs: modifiedMs,
      stamp: stamp,
    );

    if (existingIndex >= 0) {
      collection[existingIndex] = entry;
      dedup[key] = {'key': target, 'entryId': entryKey, 'hlc': stamp};
      return 'updated';
    }

    // Mapping changed: drop the old copy from the previous collection.
    if (prior is Map) {
      final oldKey = prior['key']?.toString();
      final oldEntry = prior['entryId']?.toString();
      if (oldKey != null && oldKey != target && oldEntry != null) {
        collections[oldKey]?.removeWhere((e) => e['id'] == oldEntry);
      }
    }
    collection.insert(0, entry);
    dedup[key] = {'key': target, 'entryId': entryKey, 'hlc': stamp};
    return 'added';
  }

  /// Removes a record deleted in Health Connect. Returns number of entries removed.
  static int removeRecord(
    String recordId, {
    required Map<String, dynamic> dedup,
    required Map<String, List<Map<String, dynamic>>> collections,
  }) {
    if (recordId.isEmpty) return 0;
    final keys = dedup.keys.where((k) => k == recordId || k.endsWith('|$recordId')).toList();
    var removed = 0;
    for (final key in keys) {
      final meta = dedup[key];
      if (meta is Map) {
        final target = meta['key']?.toString();
        final entryKey = meta['entryId']?.toString();
        if (target != null && entryKey != null) {
          final list = collections[target];
          if (list != null) {
            final before = list.length;
            list.removeWhere((e) => e['id'] == entryKey);
            if (list.length != before) removed++;
          }
        }
      }
      dedup.remove(key);
    }
    return removed;
  }

  static Map<String, dynamic> _buildEntry({
    required String type,
    required String target,
    required Map<String, dynamic> record,
    required String source,
    required String recordId,
    required String entryKey,
    required double value,
    required int startMs,
    required int modifiedMs,
    required String stamp,
  }) {
    final local = DateTime.fromMillisecondsSinceEpoch(startMs).toLocal();
    final modified = DateTime.fromMillisecondsSinceEpoch(modifiedMs <= 0 ? startMs : modifiedMs).toLocal();
    final date = OmniData.ymd(local);
    String two(int n) => n.toString().padLeft(2, '0');
    final hm = '${two(local.hour)}:${two(local.minute)}';
    final base = <String, dynamic>{
      'id': entryKey,
      'source': source,
      'externalSource': source,
      'externalRecordId': recordId,
      'healthType': type,
      'hlc': stamp,
      'date': date,
      'time': hm,
      'timestamp': local.toIso8601String(),
      'updatedAt': modified.toIso8601String(),
      'importedFrom': 'health_connect',
    };

    switch (target) {
      case 'omni_water':
        final ml = value.round();
        return {...base, 'amountMl': ml, 'amount': ml};
      case 'omni_sleep':
        final endMs = (record['end'] is num)
            ? (record['end'] as num).toInt()
            : startMs + (value * 3600000).round();
        final end = DateTime.fromMillisecondsSinceEpoch(endMs).toLocal();
        return {
          ...base,
          'bedtime': hm,
          'wakeTime': '${two(end.hour)}:${two(end.minute)}',
          'duration': double.parse(value.toStringAsFixed(2)),
          'endTimestamp': end.toIso8601String(),
          'notes': '',
        };
      case 'omni_weight':
        return {...base, 'weight': double.parse(value.toStringAsFixed(2))};
      case 'omni_glucose':
        return {
          ...base,
          'value': double.parse(value.toStringAsFixed(1)),
          'unit': 'mg/dL',
          'type': local.hour < 10 ? 'fasting' : 'post_meal',
          'notes': '',
        };
      case 'omni_activity':
      default:
        if (type == 'steps') {
          return {...base, 'steps': value.round(), 'durationMin': 0, 'notes': ''};
        }
        return {...base, 'durationMin': double.parse(value.toStringAsFixed(1)), 'notes': ''};
    }
  }
}

class HealthSyncReport {
  final int added;
  final int updated;
  final int removed;
  final int skipped;
  final bool full;
  final String? error;

  const HealthSyncReport({
    this.added = 0,
    this.updated = 0,
    this.removed = 0,
    this.skipped = 0,
    this.full = false,
    this.error,
  });

  int get changed => added + updated + removed;
  bool get ok => error == null;
}

class HealthConnectService {
  HealthConnectService._();
  static final HealthConnectService instance = HealthConnectService._();

  static const String dedupKey = 'omni_health_ingest_v1';
  static const String stateKey = 'omni_health_sync_state';
  static const String mappingKey = 'omni_health_mapping';

  bool _syncing = false;
  bool get isSyncing => _syncing;

  Map<String, String> loadMapping() {
    final out = Map<String, String>.from(HealthIngestor.defaultMapping);
    final raw = LocalStore.instance.getString(mappingKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            final name = key.toString();
            if (!HealthIngestor.recordTypes.contains(name)) return;
            final target = (value ?? 'off').toString();
            if (target == 'off' || HealthIngestor.templateKeys.contains(target)) {
              out[name] = target;
            }
          });
        }
      } catch (_) {}
    }
    return out;
  }

  Future<void> saveMapping(Map<String, String> mapping) {
    final clean = <String, String>{};
    for (final type in HealthIngestor.recordTypes) {
      final value = mapping[type] ?? 'off';
      clean[type] = (value == 'off' || HealthIngestor.templateKeys.contains(value)) ? value : 'off';
    }
    return LocalStore.instance.setString(mappingKey, jsonEncode(clean));
  }

  Map<String, dynamic> loadSyncState() {
    final raw = LocalStore.instance.getString(stateKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return {};
  }

  Map<String, dynamic> _loadDedup() {
    final raw = LocalStore.instance.getString(dedupKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return {};
  }

  Future<void> _saveDedup(Map<String, dynamic> dedup) async {
    if (dedup.length > 20000) {
      final keep = dedup.keys.skip(dedup.length - 15000);
      final trimmed = <String, dynamic>{};
      for (final key in keep) {
        trimmed[key] = dedup[key];
      }
      dedup = trimmed;
    }
    await LocalStore.instance.setString(dedupKey, jsonEncode(dedup));
  }

  /// Runs a full backfill when [full] is true or no token is stored, otherwise
  /// an incremental `ChangesToken` sync. Expired tokens fall back to a full sync.
  Future<HealthSyncReport> sync({bool full = false, int days = 30}) async {
    if (!AndroidIntegration.isSupported) return const HealthSyncReport(error: 'unsupported');
    if (_syncing) return const HealthSyncReport(error: 'busy');
    _syncing = true;
    try {
      final status = await AndroidIntegration.healthStatus();
      if (status['status'] != 'available') {
        return HealthSyncReport(error: (status['status'] ?? 'unavailable').toString());
      }
      final granted = await AndroidIntegration.healthGranted();
      if (granted.isEmpty) return const HealthSyncReport(error: 'permission');

      final mapping = loadMapping();
      final dedup = _loadDedup();
      final collections = <String, List<Map<String, dynamic>>>{};
      for (final key in HealthIngestor.templateKeys) {
        collections[key] = LocalStore.instance.getList(key);
      }
      final state = loadSyncState();
      var added = 0, updated = 0, removed = 0, skipped = 0;
      var token = state['token']?.toString();
      var didFull = full || token == null || token.isEmpty;

      void applyRecords(List<dynamic> records) {
        for (final raw in records) {
          if (raw is! Map) continue;
          final outcome = HealthIngestor.applyUpsert(
            Map<String, dynamic>.from(raw),
            mapping: mapping,
            dedup: dedup,
            collections: collections,
          );
          if (outcome == 'added') {
            added++;
          } else if (outcome == 'updated') {
            updated++;
          } else {
            skipped++;
          }
        }
      }

      if (!didFull) {
        var currentToken = token ?? '';
        var pages = 0;
        while (pages < 20) {
          pages++;
          final res = await AndroidIntegration.healthChanges(currentToken);
          final error = res['error']?.toString();
          if (error != null && error.isNotEmpty) {
            if (error.toLowerCase().contains('token')) {
              didFull = true;
              break;
            }
            return HealthSyncReport(error: error);
          }
          if (res['expired'] == true) {
            didFull = true;
            break;
          }
          applyRecords((res['changes'] as List?) ?? const []);
          final deletions = (res['deletions'] as List?) ?? const [];
          for (final id in deletions) {
            removed += HealthIngestor.removeRecord(
              id.toString(),
              dedup: dedup,
              collections: collections,
            );
          }
          currentToken = res['nextToken']?.toString() ?? currentToken;
          token = currentToken;
          if (res['hasMore'] != true) break;
        }
      }

      if (didFull) {
        final res = await AndroidIntegration.healthInitialSync(days: days);
        final error = res['error']?.toString();
        if (error != null && error.isNotEmpty) return HealthSyncReport(error: error);
        applyRecords((res['records'] as List?) ?? const []);
        token = res['token']?.toString() ?? token;
      }

      for (final entry in collections.entries) {
        await LocalStore.instance.setList(entry.key, entry.value);
      }
      await _saveDedup(dedup);
      await LocalStore.instance.setString(
        stateKey,
        jsonEncode({
          'token': token ?? '',
          'lastSyncAt': DateTime.now().toIso8601String(),
          'full': didFull,
          'added': added,
          'updated': updated,
          'removed': removed,
          'skipped': skipped,
        }),
      );
      if (added + updated + removed > 0) omniDataRevision.value = omniDataRevision.value + 1;
      return HealthSyncReport(
        added: added,
        updated: updated,
        removed: removed,
        skipped: skipped,
        full: didFull,
      );
    } catch (e) {
      return HealthSyncReport(error: e.toString());
    } finally {
      _syncing = false;
    }
  }
}

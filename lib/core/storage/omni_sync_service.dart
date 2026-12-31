import 'dart:convert';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import 'local_store.dart';

/// Cross-Device Zero-Knowledge Sync Service (.omnivault v1)
///
/// Mirrors src/utils/syncEngine.ts so Flutter Android APKs, the React Web App,
/// and the Rust Tauri Desktop App exchange identical .omnivault bundles and
/// compact OMNI1: clipboard sync codes with deterministic record-level merge.
class OmniSyncService {
  static const int schemaVersion = 1;
  static const String formatId = 'omni-vault';
  static const String compactPrefix = 'OMNI1:';

  /// Must stay identical to CORE_DATA_KEYS in Web and Desktop omniStore.ts.
  /// Includes the real tracker keys used by the screens plus legacy aliases so
  /// old backups and older builds keep working.
  static const Set<String> allowedSyncKeys = {
    'omni_glucose',
    'omni_glucose_unit',
    'omni_bp',
    'omni_water',
    'omni_meals',
    'omni_food',
    'omni_custom_foods',
    'omni_sleep',
    'omni_activity',
    'omni_habits',
    'omni_custom_habits',
    'omni_dental',
    'omni_teeth_issues',
    'omni_dentist_visits',
    'omni_weight',
    'omni_user_height',
    'omni_height_cm',
    'omni_cycles',
    'omni_reproductive_cycles',
    'omni_sexual',
    'omni_reproductive_sexual',
    'omni_vision_prescriptions',
    'omni_vision_exams',
    'omni_vision',
    'omni_hearing_tests',
    'omni_hearing',
    'omni_tinnitus',
    'omni_hearing_tinnitus',
    'omni_noise_exposure',
    'omni_hearing_noise',
    'omni_skin_wounds',
    'omni_skin_daily',
    'omni_skin',
    'omni_urination',
    'omni_bladder',
    'omni_bladder_urination',
    'omni_uti',
    'omni_bladder_uti',
    'omni_nails',
    'omni_fungal',
    'omni_nails_fungal',
    'omni_liver',
    'omni_liver_logs',
    'omni_liver_alcohol_free_days',
    'omni_intestines',
    'omni_lungs',
    'omni_spleen',
    'omni_gallbladder',
    'omni_small_intestine',
    'omni_large_intestine',
    'omni_appointments',
    'omni_doctor_appointments',
    'omni_insulin_sites',
    'omni_insulin',
    'omni_foot_diary',
    'omni_lab_results',
    'omni_pills',
    'omni_pill_logs',
    'omni_voice_commands',
    'omni_voice_recordings',
    'omni_voice_log',
    'omni_meditation_sessions',
    'omni_stress_sessions',
    'omni_barbershop',
    'omni_barber',
    'omni_bone_cracking',
    'omni_caffeine',
    'omni_forgetfulness',
    'omni_readings',
    'omni_growth_readings',
    'omni_writings',
    'omni_growth_writings',
    'omni_fun_activities',
    'omni_growth_fun',
    'omni_social_interactions',
    'omni_growth_social',
    'omni_experiments',
    'omni_hair',
    'omni_hair_checks',
    'omni_hand_gesture',
    'omni_hand_therapy',
    'omni_hygiene',
    'omni_salt_sugar',
    'omni_user_name',
    'omni_focus_profile',
    'omni_settings',
    'omni_user_prefs_v2',
    'omni_custom_themes_v2',
    'omni_active_theme_id_v2',
    'omni_anatomy_sex',
    'omni_anatomy_quality',
    'omni_notifications_read',
    'omni_reminders',
    'omni_report_from',
    'omni_report_to',
    'omni_report_groups',
    'omni_ai_chats',
    'omni_ai_settings',
    'omni_core_v1',
    'omni_health_ingest_v1',
    'omni_health_mapping',
  };

  /// Export current local SharedPreferences keys into an .omnivault JSON map.
  /// Pass [encryptFn] + [sha256Fn] (e.g. via `pointycastle` or `cryptography`
  /// package on mobile) to enable AES-GCM-256 passphrase encryption matching Web/Desktop.
  static Future<Map<String, dynamic>> exportBundle({
    String deviceLabel = 'Flutter Android',
    String deviceId = 'android_device',
    required Future<String> Function(String input) sha256Hex,
    Future<String> Function(String plainText)? encryptPayload,
  }) async {
    await LocalStore.instance.init();
    final prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> dataMap = {};
    for (final key in allowedSyncKeys) {
      final raw = LocalStore.instance.getString(key);
      if (raw == null || raw.isEmpty) continue;
      try {
        dataMap[key] = jsonDecode(raw);
      } catch (_) {
        dataMap[key] = raw;
      }
    }

    final canonical = stableStringify(dataMap);
    final checksum = await sha256Hex(canonical);
    final encrypted = encryptPayload != null;
    final payload = encrypted ? await encryptPayload(canonical) : canonical;

    return {
      'format': formatId,
      'version': schemaVersion,
      'deviceId': deviceId,
      'deviceLabel': deviceLabel,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'encrypted': encrypted,
      'checksum': checksum,
      'payload': payload,
    };
  }

  /// Encode an .omnivault bundle map as a compact OMNI1: base64url sync code.
  static String encodeCompactCode(Map<String, dynamic> bundle) {
    final bytes = utf8.encode(jsonEncode(bundle));
    final b64 = base64UrlEncode(bytes).replaceAll('=', '');
    return '$compactPrefix$b64';
  }

  /// Decode either a compact OMNI1: code or raw .omnivault JSON text.
  static String decodeCompactCode(String input) {
    final trimmed = input.trim();
    if (!trimmed.startsWith(compactPrefix)) return trimmed;
    final raw = trimmed.substring(compactPrefix.length);
    final normalized = base64Url.normalize(raw);
    final Uint8List bytes = base64Url.decode(normalized);
    return utf8.decode(bytes);
  }

  /// Deterministic record-level merge mirroring src/utils/syncEngine.ts.
  static Map<String, dynamic> mergeMaps(
    Map<String, dynamic> localMap,
    Map<String, dynamic> incomingMap,
  ) {
    final Map<String, dynamic> merged = Map<String, dynamic>.from(localMap);
    for (final entry in incomingMap.entries) {
      if (!allowedSyncKeys.contains(entry.key)) continue;
      final incomingVal = entry.value;
      if (incomingVal == null) continue;
      final localVal = localMap[entry.key];

      if (incomingVal is List) {
        final localList = localVal is List ? localVal : [];
        final Map<String, Map<String, dynamic>> recordMap = {};

        for (final item in localList) {
          if (item is Map) {
            final m = Map<String, dynamic>.from(item);
            recordMap[_recordId(m)] = m;
          }
        }
        for (final item in incomingVal) {
          if (item is Map) {
            final m = Map<String, dynamic>.from(item);
            final id = _recordId(m);
            final existing = recordMap[id];
            if (existing == null || _recordTimestamp(m) >= _recordTimestamp(existing)) {
              recordMap[id] = m;
            }
          }
        }
        final combined = recordMap.values.toList()
          ..sort((a, b) => _recordTimestamp(b).compareTo(_recordTimestamp(a)));
        merged[entry.key] = combined;
      } else {
        merged[entry.key] = incomingVal;
      }
    }
    return merged;
  }

  static String _recordId(Map<String, dynamic> item) {
    final rawId = item['id'];
    if (rawId != null && rawId.toString().trim().isNotEmpty) {
      return rawId.toString().trim();
    }
    return 'fp:${item['date'] ?? ''}|${item['time'] ?? ''}|${item['timestamp'] ?? ''}|'
        '${item['value'] ?? item['amount'] ?? item['systolic'] ?? item['weight'] ?? item['name'] ?? ''}';
  }

  static int _recordTimestamp(Map<String, dynamic> item) {
    for (final field in ['updatedAt', 'timestamp', 'createdAt', 'date']) {
      final v = item[field];
      if (v is int) return v;
      if (v is String && v.isNotEmpty) {
        final parsed = DateTime.tryParse(v);
        if (parsed != null) return parsed.millisecondsSinceEpoch;
      }
    }
    return 0;
  }

  /// Canonical JSON stringify with sorted object keys for cross-platform SHA-256 parity.
  static String stableStringify(dynamic value) {
    if (value == null || value is num || value is bool || value is String) {
      return jsonEncode(value);
    }
    if (value is List) {
      return '[${value.map(stableStringify).join(',')}]';
    }
    if (value is Map) {
      final keys = value.keys.map((k) => k.toString()).toList()..sort();
      return '{${keys.map((k) => '${jsonEncode(k)}:${stableStringify(value[k])}').join(',')}}';
    }
    return jsonEncode(value.toString());
  }
}

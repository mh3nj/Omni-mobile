import 'dart:convert';

import 'package:intl/intl.dart';

import '../storage/local_store.dart';

const _kFlag = 'omni_legacy_migrated';

/// One-time migration of old mobile record shapes and old mobile storage keys
/// to the web-compatible keys and record shapes used by Omni v3.1.
Future<void> migrateLegacyStorage() async {
  await LocalStore.instance.init();
  if (LocalStore.instance.getString(_kFlag) == '1') return;

  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

  String dateOf(dynamic raw) {
    final s = raw?.toString() ?? '';
    final dt = DateTime.tryParse(s);
    return dt == null ? today : DateFormat('yyyy-MM-dd').format(dt);
  }

  String hmOf(dynamic raw) {
    final s = raw?.toString() ?? '';
    final dt = DateTime.tryParse(s);
    return dt == null ? '08:00' : DateFormat('HH:mm').format(dt);
  }

  bool normalized = false;

  Future<bool> normList(String key, void Function(Map<String, dynamic> e) fix) async {
    final raw = LocalStore.instance.getString(key);
    if (raw == null || raw.isEmpty) return false;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return false;
      var changed = false;
      final out = <Map<String, dynamic>>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final m = Map<String, dynamic>.from(item);
        final before = jsonEncode(m);
        if (m['id'] == null || m['id'].toString().isEmpty) {
          m['id'] = '${DateTime.now().microsecondsSinceEpoch}${out.length}';
        }
        fix(m);
        if (jsonEncode(m) != before) changed = true;
        out.add(m);
      }
      if (changed) {
        await LocalStore.instance.setString(key, jsonEncode(out));
        normalized = true;
      }
      return out.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  await normList('omni_water', (e) {
    if (e['amount'] == null) e['amount'] = e['amountMl'] ?? e['ml'] ?? e['value'] ?? 0;
    if (e['date'] == null) e['date'] = dateOf(e['time'] ?? e['timestamp']);
    if (e['timestamp'] == null && e['time'] != null) e['timestamp'] = e['time'];
    if (e['time'] == null) e['time'] = hmOf(e['timestamp'] ?? e['date']);
  });
  await normList('omni_bp', (e) {
    if (e['timestamp'] == null && e['time'] != null) e['timestamp'] = e['time'];
    if (e['date'] == null) e['date'] = dateOf(e['time'] ?? e['timestamp']);
    if (e['time'] == null) e['time'] = hmOf(e['timestamp'] ?? e['date']);
  });
  await normList('omni_glucose', (e) {
    if (e['timestamp'] == null && e['time'] != null) e['timestamp'] = e['time'];
    if (e['date'] == null) e['date'] = dateOf(e['time'] ?? e['timestamp']);
    if (e['unit'] == null) e['unit'] = 'mg/dL';
    if (e['type'] == null) e['type'] = 'fasting';
  });
  await normList('omni_weight', (e) {
    if (e['weight'] == null) e['weight'] = e['kg'] ?? e['value'] ?? 0;
    if (e['date'] == null) e['date'] = dateOf(e['time'] ?? e['timestamp']);
  });
  await normList('omni_sleep', (e) {
    if (e['wakeTime'] == null) e['wakeTime'] = hmOf(e['waketime'] ?? e['timestamp'] ?? e['time']);
    final bed = e['bedtime'];
    if (bed == null || bed.toString().contains('T')) {
      e['bedtime'] = hmOf(bed ?? e['time'] ?? e['timestamp']);
    }
    if (e['date'] == null) e['date'] = dateOf(e['time'] ?? e['timestamp'] ?? e['waketime']);
    if (e['quality'] == null) e['quality'] = 3;
  });
  await normList('omni_activity', (e) {
    if (e['duration'] == null) e['duration'] = e['durationMin'] ?? e['minutes'] ?? 0;
    if (e['type'] == null) e['type'] = 'other';
    if (e['intensity'] == null) e['intensity'] = 'moderate';
    if (e['calories'] == null) e['calories'] = ((e['duration'] as num?)?.toDouble() ?? 0) * 4.5;
    if (e['date'] == null) e['date'] = dateOf(e['time'] ?? e['timestamp']);
  });
  await normList('omni_caffeine', (e) {
    if (e['amount'] == null) e['amount'] = e['mg'] ?? 0;
    if (e['date'] == null) e['date'] = dateOf(e['time'] ?? e['timestamp']);
    if (e['time'] == null) e['time'] = hmOf(e['timestamp'] ?? e['date']);
    if (e['timestamp'] == null) e['timestamp'] = e['time'];
  });

  // Copy old mobile keys to the web keys, only when the new key has no data yet.
  final keyMap = {
    'omni_cycles': 'omni_reproductive_cycles',
    'omni_sexual': 'omni_reproductive_sexual',
    'omni_urination': 'omni_bladder',
    'omni_uti': 'omni_bladder_uti',
    'omni_skin_daily': 'omni_skin',
    'omni_vision_prescriptions': 'omni_vision',
    'omni_hearing_tests': 'omni_hearing',
    'omni_tinnitus': 'omni_hearing_tinnitus',
    'omni_noise_exposure': 'omni_hearing_noise',
    'omni_fungal': 'omni_nails_fungal',
    'omni_insulin_sites': 'omni_insulin',
    'omni_appointments': 'omni_doctor_appointments',
    'omni_barbershop': 'omni_barber',
    'omni_meditation_sessions': 'omni_stress_sessions',
    'omni_hand_gesture': 'omni_hand_therapy',
    'omni_hair': 'omni_hair_checks',
    'omni_liver': 'omni_liver_logs',
    'omni_user_height': 'omni_height_cm',
  };
  for (final entry in keyMap.entries) {
    final newRaw = LocalStore.instance.getString(entry.key);
    final oldRaw = LocalStore.instance.getString(entry.value);
    final newEmpty = newRaw == null || newRaw.isEmpty || newRaw == '[]';
    if (!newEmpty || oldRaw == null || oldRaw.isEmpty) continue;
    if (entry.value == 'omni_height_cm') {
      await LocalStore.instance.setString(entry.key, oldRaw);
      normalized = true;
      continue;
    }
    if (entry.key == 'omni_liver') {
      try {
        final decoded = jsonDecode(oldRaw);
        if (decoded is List && decoded.isNotEmpty) {
          final mapped = decoded.whereType<Map>().map((e) {
            final units = (e['alcoholUnits'] as num?) ?? (e['units'] as num?) ?? 0;
            return {
              'id': (e['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
              'date': e['date'] ?? dateOf(e['time']),
              'alcoholConsumed': e['alcoholConsumed'] ?? (units > 0),
              'alcoholUnits': units,
              'fattyLiverRisk': 'low',
              'symptoms': e['symptoms'] is List ? e['symptoms'] : <String>[],
              if (e['notes'] != null) 'notes': e['notes'],
            };
          }).toList();
          await LocalStore.instance.setString(entry.key, jsonEncode(mapped));
          normalized = true;
          continue;
        }
      } catch (_) {}
    }
    await LocalStore.instance.setString(entry.key, oldRaw);
    normalized = true;
  }

  for (final entry in keyMap.entries) {
    final newRaw = LocalStore.instance.getString(entry.key);
    if (newRaw != null && newRaw.isNotEmpty && newRaw != '[]') {
      await LocalStore.instance.setString(entry.value, '');
    }
  }

  // Old food log -> web meal shape.
  final mealsRaw = LocalStore.instance.getString('omni_meals');
  final oldFoodRaw = LocalStore.instance.getString('omni_food');
  if ((mealsRaw == null || mealsRaw.isEmpty || mealsRaw == '[]') && oldFoodRaw != null && oldFoodRaw.isNotEmpty) {
    try {
      final decoded = jsonDecode(oldFoodRaw);
      if (decoded is List && decoded.isNotEmpty) {
        final mapped = decoded.whereType<Map>().map((e) {
          final items = e['items'] is List
              ? e['items']
              : [
                  {
                    'name': (e['name'] ?? e['foodName'] ?? 'Food').toString(),
                    'carbs': (e['carbs'] as num?) ?? 0,
                    'calories': (e['calories'] as num?) ?? 0,
                    'protein': (e['protein'] as num?) ?? 0,
                    'fat': (e['fat'] as num?) ?? 0,
                  }
                ];
          return {
            'id': (e['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
            'date': e['date'] ?? dateOf(e['time']),
            'mealType': e['mealType'] ?? e['type'] ?? 'lunch',
            'items': items,
            'totalCarbs': e['totalCarbs'] ?? e['carbs'] ?? 0,
            if (e['notes'] != null) 'notes': e['notes'],
          };
        }).toList();
        await LocalStore.instance.setString('omni_meals', jsonEncode(mapped));
        await LocalStore.instance.setString('omni_food', '');
        normalized = true;
      }
    } catch (_) {}
  }

  // Old voice recordings -> web voice recording shape.
  final recRaw = LocalStore.instance.getString('omni_voice_recordings');
  final oldVoiceRaw = LocalStore.instance.getString('omni_voice_log');
  if ((recRaw == null || recRaw.isEmpty || recRaw == '[]') && oldVoiceRaw != null && oldVoiceRaw.isNotEmpty) {
    try {
      final decoded = jsonDecode(oldVoiceRaw);
      if (decoded is List && decoded.isNotEmpty) {
        final mapped = decoded.whereType<Map>().map((e) {
          final t = DateTime.tryParse((e['time'] ?? e['timestamp'] ?? '').toString()) ?? DateTime.now();
          return {
            'id': (e['id'] ?? t.microsecondsSinceEpoch).toString(),
            'timestamp': t.toIso8601String(),
            'title': (e['title'] ?? 'Recording ${DateFormat('MMM d, HH:mm').format(t)}').toString(),
            'notes': (e['notes'] ?? '').toString(),
            'audioData': (e['audioData'] ?? '').toString(),
            'duration': ((e['duration'] as num?)?.toDouble()) ?? (((e['durationMs'] as num?)?.toDouble() ?? 0) / 1000),
          };
        }).toList();
        await LocalStore.instance.setString('omni_voice_recordings', jsonEncode(mapped));
        await LocalStore.instance.setString('omni_voice_log', '');
        normalized = true;
      }
    } catch (_) {}
  }

  // Old pills lacked startDate.
  await normList('omni_pills', (e) {
    if (e['taken'] == true) return;
    if (e['startDate'] == null) e['startDate'] = today;
    if (e['active'] == null) e['active'] = true;
    if (e['times'] is List) {
      e['times'] = (e['times'] as List).map((t) {
        final s = t.toString();
        return s.contains('T') ? hmOf(s) : s;
      }).toList();
    }
  });

  await LocalStore.instance.setString(_kFlag, '1');
  if (normalized) {
    // Signal only; services read fresh values on next load.
  }
}

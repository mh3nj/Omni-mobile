import 'local_store.dart';

/// Unified reader for all locally stored Omni records.
///
/// The Flutter trackers persist ISO `time` strings (e.g. water `amountMl`),
/// while the web/desktop apps persist `date` + `time` strings and different
/// field aliases (`amount`, `duration`, `weight`). Every engine and screen
/// reads through these helpers so both shapes work, including imported
/// `.omnivault` data.
class OmniData {
  OmniData._();

  static String ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String todayYmd([DateTime? now]) => ymd(now ?? DateTime.now());

  static double _num(dynamic v) {
    if (v is num) return v.toDouble();
    if (v == null) return 0;
    return double.tryParse(v.toString()) ?? 0;
  }

  /// Resolves an entry timestamp from any supported field shape.
  static DateTime? entryTime(Map<String, dynamic> e) {
    for (final key in ['timestamp', 'time', 'createdAt', 'updatedAt']) {
      final v = e[key];
      if (v is String && v.contains('T')) {
        final parsed = DateTime.tryParse(v);
        if (parsed != null) return parsed.toLocal();
      }
      if (v is int && v > 1000000000000) {
        return DateTime.fromMillisecondsSinceEpoch(v);
      }
    }
    final date = e['date']?.toString();
    if (date != null && date.length >= 10) {
      final base = DateTime.tryParse(date.substring(0, 10));
      if (base != null) {
        final time = e['time']?.toString();
        if (time != null && RegExp(r'^\d{1,2}:\d{2}').hasMatch(time)) {
          final parts = time.split(':');
          return DateTime(
            base.year,
            base.month,
            base.day,
            int.tryParse(parts[0]) ?? 0,
            parts.length > 1 ? int.tryParse(parts[1].split(' ').first) ?? 0 : 0,
          );
        }
        return DateTime(base.year, base.month, base.day, 12);
      }
    }
    final bed = e['bedtime']?.toString();
    if (bed != null) if (DateTime.tryParse(bed) != null) return DateTime.tryParse(bed)!.toLocal();
    return null;
  }

  static String entryDate(Map<String, dynamic> e) {
    final t = entryTime(e);
    return t == null ? '' : ymd(t);
  }

  static List<Map<String, dynamic>> sortedNewest(List<Map<String, dynamic>> list) {
    final copy = [...list];
    copy.sort((a, b) {
      final ta = entryTime(a)?.millisecondsSinceEpoch ?? 0;
      final tb = entryTime(b)?.millisecondsSinceEpoch ?? 0;
      return tb.compareTo(ta);
    });
    return copy;
  }

  static double waterMl(Map<String, dynamic> e) => _num(e['amountMl'] ?? e['amount'] ?? e['ml'] ?? e['value']);

  static double caffeineMg(Map<String, dynamic> e) => _num(e['mg'] ?? e['amount'] ?? e['caffeine']);

  static double? sleepHours(Map<String, dynamic> e) {
    final direct = e['duration'] ?? e['hours'];
    if (direct != null) {
      final v = _num(direct);
      if (v > 0) return v;
    }
    final bed = DateTime.tryParse(e['bedtime']?.toString() ?? '');
    final wake = DateTime.tryParse(e['waketime']?.toString() ?? '');
    if (bed != null && wake != null) {
      var diff = wake.difference(bed).inMinutes / 60.0;
      if (diff < 0) diff += 24;
      return diff;
    }
    return null;
  }

  /// Sleep quality on a 0-100 scale (accepts 1-5 stars or 0-100 percent).
  static double? sleepQualityPct(Map<String, dynamic> e) {
    final q = e['qualityPct'] ?? e['quality'];
    if (q == null) return null;
    final v = _num(q);
    if (v <= 0) return null;
    return v <= 5 ? (v * 20).clamp(0, 100).toDouble() : v.clamp(0, 100).toDouble();
  }

  static double activityMin(Map<String, dynamic> e) => _num(e['durationMin'] ?? e['duration'] ?? e['minutes']);

  static double weightKg(Map<String, dynamic> e) => _num(e['kg'] ?? e['weight'] ?? e['value']);

  /// Glucose normalized to mg/dL (handles mmol/L readings).
  static double glucoseMgDl(Map<String, dynamic> e) {
    final v = _num(e['value']);
    final unit = e['unit']?.toString().toLowerCase() ?? '';
    if (unit.contains('mmol')) return v * 18.0182;
    return v;
  }

  static bool isToday(Map<String, dynamic> e, [DateTime? now]) => entryDate(e) == todayYmd(now);

  static List<Map<String, dynamic>> _l(String key) => LocalStore.instance.getList(key);

  static List<Map<String, dynamic>> _combine(List<String> keys) {
    final out = <Map<String, dynamic>>[];
    for (final k in keys) {
      out.addAll(_l(k));
    }
    return out;
  }

  /// Loads every tracker collection under the same logical names the
  /// web/desktop synergy engine uses.
  static Map<String, List<Map<String, dynamic>>> loadSynergyInput() {
    return {
      'caffeine': _l('omni_caffeine'),
      'water': _l('omni_water'),
      'bp': _l('omni_bp'),
      'glucose': _l('omni_glucose'),
      'sleep': _l('omni_sleep'),
      'activity': _l('omni_activity'),
      'saltSugar': _l('omni_salt_sugar'),
      'pills': _l('omni_pills'),
      'pillLogs': _l('omni_pill_logs'),
      'food': _combine(['omni_meals', 'omni_food']),
      'weight': _l('omni_weight'),
      'vision': _combine(['omni_vision_exams', 'omni_vision_prescriptions', 'omni_vision']),
      'hearingTests': _combine(['omni_hearing_tests', 'omni_hearing']),
      'hearingTinnitus': _combine(['omni_tinnitus', 'omni_hearing_tinnitus']),
      'dental': _l('omni_dental'),
      'skinDaily': _combine(['omni_skin_daily', 'omni_skin']),
      'skinWounds': _l('omni_skin_wounds'),
      'nails': _l('omni_nails'),
      'bladderUrination': _combine(['omni_urination', 'omni_bladder_urination', 'omni_bladder']),
      'bladderUTI': _combine(['omni_uti', 'omni_bladder_uti']),
      'reproductiveCycles': _combine(['omni_cycles', 'omni_reproductive_cycles']),
      'liver': _combine(['omni_liver', 'omni_liver_logs']),
      'lungs': _l('omni_lungs'),
      'spleen': _l('omni_spleen'),
      'gallbladder': _l('omni_gallbladder'),
      'smallIntestine': _l('omni_small_intestine'),
      'largeIntestine': _l('omni_large_intestine'),
      'labs': _l('omni_lab_results'),
    };
  }

  static Future<void> appendEntry(String key, Map<String, dynamic> entry) async {
    final list = LocalStore.instance.getList(key);
    list.insert(0, entry);
    await LocalStore.instance.setList(key, list);
  }
}

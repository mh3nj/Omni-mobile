import 'dart:convert';

import '../../core/storage/local_store.dart';
import '../../core/storage/omni_data.dart';

/// Result of one quick-log command.
class QuickLogOutcome {
  final bool ok;
  final String message;
  const QuickLogOutcome(this.ok, this.message);
}

/// Parses and stores a quick-log command (`w 500`, `bp 120 80`,
/// `caf espresso`, `glu 95`, `wt 74.5`, `slp 7.5 88`, `med iron`).
///
/// Shared by the in-app Quick Log sheet and queued Wear OS logs. [t] maps a
/// localization key to user text; the message is ignored by headless callers.
Future<QuickLogOutcome> executeQuickLogCommand(
  String raw, {
  required String Function(String key) t,
}) async {
  final q = raw.trim().toLowerCase();
  if (q.isEmpty) return const QuickLogOutcome(false, '');
  final parts = q.split(RegExp(r'\s+'));
  final cmd = parts[0];
  final now = DateTime.now();
  final iso = now.toIso8601String();
  final id = now.millisecondsSinceEpoch.toString();
  final today = OmniData.ymd(now);
  final hm = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  var ok = true;
  var message = '';

  try {
    if (cmd == 'w' || cmd == 'water') {
      final amt = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 250;
      final safe = amt < 1 ? 1 : amt;
      await OmniData.appendEntry('omni_water', {
        'id': id,
        'amount': safe,
        'date': today,
        'time': hm,
        'timestamp': iso,
        'updatedAt': iso,
      });
      message = '+${safe}ml ${t('quick_log.water_logged')}';
    } else if (cmd == 'bp') {
      var sys = 0;
      var dia = 0;
      if (parts.length > 1 && parts[1].contains('/')) {
        final seg = parts[1].split('/');
        sys = int.tryParse(seg[0]) ?? 0;
        dia = seg.length > 1 ? int.tryParse(seg[1]) ?? 0 : 0;
      } else {
        sys = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
        dia = int.tryParse(parts.length > 2 ? parts[2] : '') ?? 0;
      }
      if (sys < 40 || dia < 20) {
        ok = false;
        message = t('quick_log.error');
      } else {
        final pulse = parts.length > 3 ? int.tryParse(parts[3]) : null;
        await OmniData.appendEntry('omni_bp', {
          'id': id,
          'systolic': sys,
          'diastolic': dia,
          if (pulse != null) 'pulse': pulse,
          'date': today,
          'time': hm,
          'timestamp': iso,
          'updatedAt': iso,
        });
        message = 'BP $sys/$dia mmHg ${t('quick_log.bp_logged')}';
      }
    } else if (cmd == 'caf' || cmd == 'caffeine') {
      var mg = 95;
      var sourceKey = 'caffeine.coffee';
      final arg = parts.length > 1 ? parts[1] : '';
      if (arg == 'espresso') {
        mg = 64;
        sourceKey = 'caffeine.espresso';
      } else if (arg == 'double') {
        mg = 128;
      } else if (arg == 'tea') {
        mg = 47;
        sourceKey = 'caffeine.black_tea';
      } else {
        final parsed = int.tryParse(arg);
        if (parsed != null && parsed > 0) {
          mg = parsed;
          sourceKey = 'caffeine.amount_mg';
        }
      }
      await OmniData.appendEntry('omni_caffeine', {
        'id': id,
        'amount': mg,
        'source': sourceKey,
        'date': today,
        'time': hm,
        'timestamp': iso,
        'updatedAt': iso,
      });
      message = '+${mg}mg ${t('quick_log.caffeine_logged')}';
    } else if (cmd == 'glu' || cmd == 'glucose' || cmd == 'g') {
      final val = parts.length > 1 ? double.tryParse(parts[1]) : null;
      if (val == null || val <= 0) {
        ok = false;
        message = t('quick_log.error');
      } else {
        final unit = LocalStore.instance.getString('omni_glucose_unit') ?? 'mg/dL';
        await OmniData.appendEntry('omni_glucose', {
          'id': id,
          'value': val,
          'type': now.hour < 10 ? 'fasting' : 'post_meal',
          'unit': unit,
          'date': today,
          'time': hm,
          'timestamp': iso,
          'updatedAt': iso,
          'notes': '',
        });
        message = 'Glucose $val $unit ${t('quick_log.glucose_logged')}';
      }
    } else if (cmd == 'wt' || cmd == 'weight') {
      final val = parts.length > 1 ? double.tryParse(parts[1]) : null;
      if (val == null || val <= 0) {
        ok = false;
        message = t('quick_log.error');
      } else {
        var imperial = false;
        try {
          final prefsRaw = LocalStore.instance.getString('omni_settings');
          if (prefsRaw != null && prefsRaw.isNotEmpty) {
            final prefs = jsonDecode(prefsRaw);
            if (prefs is Map && prefs['unitSystem'] == 'imperial') imperial = true;
          }
        } catch (_) {}
        final weightKg = imperial ? double.parse((val / 2.20462).toStringAsFixed(1)) : val;
        await OmniData.appendEntry('omni_weight', {
          'id': id,
          'weight': weightKg,
          'date': today,
          'time': hm,
          'timestamp': iso,
          'updatedAt': iso,
        });
        message = 'Weight $val ${imperial ? 'lbs' : 'kg'} ${t('quick_log.weight_logged')}';
      }
    } else if (cmd == 'slp' || cmd == 'sleep') {
      final dur = parts.length > 1 ? double.tryParse(parts[1]) : null;
      if (dur == null || dur <= 0) {
        ok = false;
        message = t('quick_log.error');
      } else {
        final qualPct = int.tryParse(parts.length > 2 ? parts[2] : '') ?? 80;
        final stars = ((qualPct.clamp(0, 100)) / 20).round().clamp(1, 5);
        final bed = now.subtract(Duration(minutes: (dur * 60).round()));
        String hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
        await OmniData.appendEntry('omni_sleep', {
          'id': id,
          'date': today,
          'bedtime': hhmm(bed),
          'wakeTime': hhmm(now),
          'duration': dur,
          'quality': stars,
          'timestamp': iso,
          'updatedAt': iso,
          'notes': '',
        });
        message = 'Sleep ${dur}h ($qualPct%)';
      }
    } else if (cmd == 'med' || cmd == 'pill') {
      final name = parts.sublist(1).join(' ');
      if (name.isEmpty) {
        ok = false;
        message = t('quick_log.error');
      } else {
        await OmniData.appendEntry('omni_pills', {
          'id': id,
          'name': name,
          'date': today,
          'time': hm,
          'taken': true,
          'timestamp': iso,
          'updatedAt': iso,
        });
        message = 'Pill "$name" ${t('quick_log.pill_logged')}';
      }
    } else {
      message = '${t('quick_log.executed')}: "$q"';
    }
  } catch (_) {
    ok = false;
    message = t('quick_log.error');
  }
  return QuickLogOutcome(ok, message);
}

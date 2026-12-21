import 'dart:math' as math;

/// Pure Dart Cross-Organ Synergy & Pharmacokinetic Caffeine Engine
///
/// Matches src/utils/synergyEngine.ts behavior with zero fake fallback vitals,
/// configurable caffeine half-life / bedtime, and real interaction detection.
class CaffeineCurvePoint {
  final int hourOffset;
  final String clockLabel;
  final int mgRemaining;
  final bool isBedtime;

  const CaffeineCurvePoint({
    required this.hourOffset,
    required this.clockLabel,
    required this.mgRemaining,
    required this.isBedtime,
  });
}

class SynergySnapshot {
  final int? overallScore;
  final int currentCaffeineMg;
  final int bedtimeCaffeineMg;
  final bool caffeineWarning;
  final List<CaffeineCurvePoint> decayCurve;
  final List<String> activeInteractions;

  const SynergySnapshot({
    required this.overallScore,
    required this.currentCaffeineMg,
    required this.bedtimeCaffeineMg,
    required this.caffeineWarning,
    required this.decayCurve,
    required this.activeInteractions,
  });
}

class SynergyEngine {
  static SynergySnapshot compute({
    required List<Map<String, dynamic>> caffeineLogs,
    required List<Map<String, dynamic>> waterLogs,
    required List<Map<String, dynamic>> bpLogs,
    required List<Map<String, dynamic>> glucoseLogs,
    required List<Map<String, dynamic>> sleepLogs,
    required List<Map<String, dynamic>> pillLogs,
    double halfLifeHours = 5.7,
    int bedtimeHour = 23,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final clampedHalfLife = halfLifeHours.clamp(2.0, 12.0);
    final currentHourFloat = now.hour + now.minute / 60.0;
    double hoursToBed = bedtimeHour - currentHourFloat;
    if (hoursToBed < 0) hoursToBed += 24;
    if (hoursToBed > 18) hoursToBed = 0;

    int evalAtOffset(double offsetH) {
      double total = 0;
      final targetMs = now.millisecondsSinceEpoch + (offsetH * 3600000).round();
      for (final log in caffeineLogs) {
        final ts = log['timestamp']?.toString() ?? log['date']?.toString();
        if (ts == null) continue;
        final dt = DateTime.tryParse(ts);
        if (dt == null) continue;
        final elapsedH = (targetMs - dt.millisecondsSinceEpoch) / 3600000.0;
        if (elapsedH >= 0 && elapsedH < 48) {
          final mg = (log['amount'] ?? log['mg'] ?? 0) as num;
          if (mg > 0) {
            total += mg * math.pow(0.5, elapsedH / clampedHalfLife);
          }
        }
      }
      return total.round();
    }

    final bedtimeOffsetRounded = hoursToBed.round();
    final curve = List.generate(13, (h) {
      final dt = now.add(Duration(hours: h));
      return CaffeineCurvePoint(
        hourOffset: h,
        clockLabel: '${dt.hour.toString().padLeft(2, '0')}:00',
        mgRemaining: evalAtOffset(h.toDouble()),
        isBedtime: h == bedtimeOffsetRounded && hoursToBed <= 12,
      );
    });

    final currentMg = evalAtOffset(0);
    final bedtimeMg = evalAtOffset(hoursToBed);

    final todayWater = waterLogs
        .where((w) => (w['date']?.toString() ?? '').startsWith(today))
        .fold<num>(0, (sum, w) => sum + ((w['amount'] ?? 0) as num));

    final hasData = caffeineLogs.isNotEmpty ||
        todayWater > 0 ||
        bpLogs.isNotEmpty ||
        glucoseLogs.isNotEmpty ||
        sleepLogs.isNotEmpty ||
        pillLogs.isNotEmpty;

    int? score;
    if (hasData) {
      int s = 100;
      if (bedtimeMg > 100) {
        s -= 15;
      } else if (bedtimeMg > 50) {
        s -= 10;
      }
      if (todayWater > 0 && todayWater < 1200) s -= 8;
      if (bpLogs.isNotEmpty) {
        final sys = (bpLogs.first['systolic'] ?? 0) as num;
        final dia = (bpLogs.first['diastolic'] ?? 0) as num;
        if (sys >= 140 || dia >= 90) {
          s -= 18;
        } else if (sys >= 130 || dia >= 85) {
          s -= 10;
        }
      }
      if (glucoseLogs.isNotEmpty) {
        final g = (glucoseLogs.first['value'] ?? 0) as num;
        if (g < 70 || g > 180) {
          s -= 18;
        } else if (g > 140) {
          s -= 12;
        }
      }
      if (sleepLogs.isNotEmpty && ((sleepLogs.first['duration'] ?? 9) as num) < 6) {
        s -= 10;
      }
      score = s.clamp(25, 100);
    }

    // Dynamic interaction detection from actual logged items
    final names = pillLogs
        .where((p) {
          final d = p['date']?.toString() ?? '';
          return d.isEmpty || d.startsWith(today);
        })
        .map((p) => (p['name'] ?? '').toString().toLowerCase())
        .toList();
    final hasStimulant = caffeineLogs
        .any((c) => (c['date']?.toString() ?? '').startsWith(today) && ((c['amount'] ?? c['mg'] ?? 0) as num) > 0);
    final interactions = <String>[];
    final hasIron = names.any((n) => n.contains('iron') || n.contains('آهن') || n.contains('eisen'));
    final hasCa = names.any((n) => n.contains('calcium') || n.contains('کلسیم'));
    final hasMg = names.any((n) => n.contains('magnesium') || n.contains('منیزیم'));
    final hasThyroid = names.any((n) => n.contains('thyroid') || n.contains('levothyroxine'));
    if (hasIron && hasStimulant) interactions.add('iron_caffeine');
    if (hasCa && hasMg) interactions.add('calcium_magnesium');
    if (hasThyroid && (hasStimulant || hasCa || hasIron)) interactions.add('thyroid_timing');

    return SynergySnapshot(
      overallScore: score,
      currentCaffeineMg: currentMg,
      bedtimeCaffeineMg: bedtimeMg,
      caffeineWarning: bedtimeMg > 50,
      decayCurve: curve,
      activeInteractions: interactions,
    );
  }
}

import 'dart:math' as math;

/// Pure offline intelligence helpers mirroring `src/utils/intelligenceEngine.ts`:
/// - OLS lab drift velocity & days-to-boundary projection
/// - N-of-1 experiment effect size (Cohen's d) evaluation
class LabDriftResult {
  final String testName;
  final String unit;
  final double latestValue;
  final double? slopePerMonth;
  final int? projectedDaysToBoundary;
  final String status; // out_of_range | drifting_toward_high | drifting_toward_low | stable | single_reading

  const LabDriftResult({
    required this.testName,
    required this.unit,
    required this.latestValue,
    this.slopePerMonth,
    this.projectedDaysToBoundary,
    required this.status,
  });
}

class ExperimentStats {
  final double baselineMean;
  final double trialMean;
  final double delta;
  final double? cohenD;
  final String verdict; // improved | worsened | neutral | collecting
  final String confidence; // insufficient | low | moderate | high

  const ExperimentStats({
    required this.baselineMean,
    required this.trialMean,
    required this.delta,
    this.cohenD,
    required this.verdict,
    required this.confidence,
  });
}

class IntelligenceEngine {
  static double _mean(List<double> xs) => xs.reduce((a, b) => a + b) / xs.length;

  static double _variance(List<double> xs, double avg) {
    if (xs.length < 2) return 0;
    return xs.fold<double>(0, (s, v) => s + (v - avg) * (v - avg)) / (xs.length - 1);
  }

  static ExperimentStats evaluateTrial({
    required List<double> baseline,
    required List<double> trial,
    required bool higherIsBetter,
  }) {
    final bMean = _mean(baseline);
    final tMean = _mean(trial);
    final delta = tMean - bMean;
    double? cohenD;
    if (baseline.length >= 2 && trial.length >= 2) {
      final bVar = _variance(baseline, bMean);
      final tVar = _variance(trial, tMean);
      final pooled = math.sqrt(
        ((baseline.length - 1) * bVar + (trial.length - 1) * tVar) /
            (baseline.length + trial.length - 2),
      );
      cohenD = pooled > 0 ? delta / pooled : (delta == 0 ? 0 : (delta > 0 ? 2 : -2));
    }

    final minN = math.min(baseline.length, trial.length);
    final absD = (cohenD ?? 0).abs();
    final confidence = (minN >= 5 && absD >= 0.8)
        ? 'high'
        : (minN >= 4 && absD >= 0.5)
            ? 'moderate'
            : (minN >= 3 ? 'low' : 'insufficient');

    String verdict;
    if (minN < 2) {
      verdict = 'collecting';
    } else if (cohenD != null && absD < 0.25) {
      verdict = 'neutral';
    } else if (higherIsBetter) {
      verdict = delta > 0 ? 'improved' : 'worsened';
    } else {
      verdict = delta < 0 ? 'improved' : 'worsened';
    }

    return ExperimentStats(
      baselineMean: double.parse(bMean.toStringAsFixed(1)),
      trialMean: double.parse(tMean.toStringAsFixed(1)),
      delta: double.parse(delta.toStringAsFixed(1)),
      cohenD: cohenD == null ? null : double.parse(cohenD.toStringAsFixed(2)),
      verdict: verdict,
      confidence: confidence,
    );
  }

  static LabDriftResult analyzeMarker({
    required String testName,
    required String unit,
    required List<MapEntry<DateTime, double>> readings,
    double? normalMin,
    double? normalMax,
  }) {
    final sorted = [...readings]..sort((a, b) => a.key.compareTo(b.key));
    final latest = sorted.last.value;
    final outHigh = normalMax != null && latest > normalMax;
    final outLow = normalMin != null && latest < normalMin;

    double? slopePerMonth;
    int? projDays;
    String? side;

    if (sorted.length >= 2) {
      final t0 = sorted.first.key.millisecondsSinceEpoch;
      final xs = sorted.map((e) => (e.key.millisecondsSinceEpoch - t0) / 86400000.0).toList();
      final ys = sorted.map((e) => e.value).toList();
      if (xs.last - xs.first >= 1) {
        final xm = _mean(xs);
        final ym = _mean(ys);
        double num = 0, den = 0;
        for (var i = 0; i < xs.length; i++) {
          num += (xs[i] - xm) * (ys[i] - ym);
          den += (xs[i] - xm) * (xs[i] - xm);
        }
        final slopePerDay = den > 0 ? num / den : 0.0;
        slopePerMonth = double.parse((slopePerDay * 30.4375).toStringAsFixed(2));
        if (!outHigh && !outLow && slopePerDay.abs() > 1e-6) {
          if (slopePerDay > 0 && normalMax != null) {
            final days = (normalMax - latest) / slopePerDay;
            if (days > 0 && days <= 730) {
              projDays = days.round();
              side = 'high';
            }
          } else if (slopePerDay < 0 && normalMin != null) {
            final days = (latest - normalMin) / slopePerDay.abs();
            if (days > 0 && days <= 730) {
              projDays = days.round();
              side = 'low';
            }
          }
        }
      }
    }

    String status = sorted.length < 2 ? 'single_reading' : 'stable';
    if (outHigh || outLow) {
      status = 'out_of_range';
    } else if (projDays != null && projDays <= 365) {
      status = side == 'high' ? 'drifting_toward_high' : 'drifting_toward_low';
    }

    return LabDriftResult(
      testName: testName,
      unit: unit,
      latestValue: latest,
      slopePerMonth: slopePerMonth,
      projectedDaysToBoundary: projDays,
      status: status,
    );
  }
}

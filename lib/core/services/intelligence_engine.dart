import 'dart:math' as math;

import '../storage/local_store.dart';
import '../storage/omni_data.dart';
import 'synergy_engine.dart';

/// Pure offline intelligence engine mirroring `src/utils/intelligenceEngine.ts`:
/// 1. 72-hour root-cause replay (chronological cross-organ trigger timeline)
/// 2. N-of-1 self-experiment evaluation (Cohen's d effect size)
/// 3. Lab drift velocity & doctor visit brief (OLS slope + boundary projection)
class LabDriftResult {
  final String testName;
  final String unit;
  final double latestValue;
  final double? slopePerMonth;
  final int? projectedDaysToBoundary;
  final String
      status; // out_of_range | drifting_toward_high | drifting_toward_low | stable | single_reading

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

// ─────────────────────────────────────────────────────────────
// 1. 72-HOUR ROOT-CAUSE REPLAY
// ─────────────────────────────────────────────────────────────

class ReplayEvent {
  final String id;
  final int timestampMs;
  final String isoDate;
  final String category;
  final String organId;
  final String title;
  final String summary;
  final String severity; // normal | warn | critical
  final double? numericValue;
  final String? titleKey;
  final String? summaryKey;
  final Map<String, String> params;

  const ReplayEvent({
    required this.id,
    required this.timestampMs,
    required this.isoDate,
    required this.category,
    required this.organId,
    required this.title,
    required this.summary,
    required this.severity,
    this.numericValue,
    this.titleKey,
    this.summaryKey,
    this.params = const {},
  });
}

class ReplaySummary {
  final double caffeineMg;
  final double waterMl;
  final double activityMinutes;
  final int pillsTaken;
  final int mealsLogged;
  final double? avgSleepHours;
  final int warningCount;

  const ReplaySummary({
    required this.caffeineMg,
    required this.waterMl,
    required this.activityMinutes,
    required this.pillsTaken,
    required this.mealsLogged,
    required this.avgSleepHours,
    required this.warningCount,
  });
}

class RootCauseReplayResult {
  final ReplayEvent trigger;
  final int windowHours;
  final List<ReplayEvent> precedingEvents;
  final ReplaySummary summary;

  const RootCauseReplayResult({
    required this.trigger,
    required this.windowHours,
    required this.precedingEvents,
    required this.summary,
  });
}

// ─────────────────────────────────────────────────────────────
// 2. N-OF-1 SELF-EXPERIMENT MODE
// ─────────────────────────────────────────────────────────────

class ExperimentMetricMeta {
  final String label;
  final String unit;
  final String defaultGoal;

  const ExperimentMetricMeta(this.label, this.unit, this.defaultGoal);
}

const Map<String, ExperimentMetricMeta> kExperimentMetricMeta = {
  'sleep_duration': ExperimentMetricMeta('Sleep Duration', 'h', 'higher'),
  'sleep_quality': ExperimentMetricMeta('Sleep Quality', '%', 'higher'),
  'bp_systolic': ExperimentMetricMeta('Systolic BP', 'mmHg', 'lower'),
  'glucose': ExperimentMetricMeta('Blood Glucose', 'mg/dL', 'lower'),
  'water_ml': ExperimentMetricMeta('Daily Water', 'ml', 'higher'),
  'activity_min': ExperimentMetricMeta('Activity Minutes', 'min', 'higher'),
};

class ExperimentTemplate {
  final String title;
  final String hypothesis;
  final String titleKey;
  final String hypothesisKey;
  final String metric;
  final String goalDirection;
  final int durationDays;

  const ExperimentTemplate({
    required this.title,
    required this.hypothesis,
    required this.titleKey,
    required this.hypothesisKey,
    required this.metric,
    required this.goalDirection,
    required this.durationDays,
  });
}

const List<ExperimentTemplate> kExperimentTemplates = [
  ExperimentTemplate(
    title: 'No caffeine after 2:00 PM',
    hypothesis:
        'Cutting afternoon caffeine should raise sleep quality and reduce bedtime alertness.',
    titleKey: 'intel.tpl_no_caffeine_title',
    hypothesisKey: 'intel.tpl_no_caffeine_hyp',
    metric: 'sleep_quality',
    goalDirection: 'higher',
    durationDays: 14,
  ),
  ExperimentTemplate(
    title: '2.5 L daily hydration floor',
    hypothesis:
        'Consistent hydration should stabilize systolic blood pressure.',
    titleKey: 'intel.tpl_hydration_title',
    hypothesisKey: 'intel.tpl_hydration_hyp',
    metric: 'bp_systolic',
    goalDirection: 'lower',
    durationDays: 14,
  ),
  ExperimentTemplate(
    title: '15-min post-meal walk',
    hypothesis:
        'Light movement after meals should lower average glucose readings.',
    titleKey: 'intel.tpl_walk_title',
    hypothesisKey: 'intel.tpl_walk_hyp',
    metric: 'glucose',
    goalDirection: 'lower',
    durationDays: 14,
  ),
  ExperimentTemplate(
    title: 'Screen-free wind-down hour',
    hypothesis:
        'Removing bright screens before bed should extend total sleep duration.',
    titleKey: 'intel.tpl_winddown_title',
    hypothesisKey: 'intel.tpl_winddown_hyp',
    metric: 'sleep_duration',
    goalDirection: 'higher',
    durationDays: 10,
  ),
];

class ExperimentDefinition {
  final String id;
  final String title;
  final String hypothesis;
  final String metric;
  final String goalDirection; // higher | lower
  final String startDate; // YYYY-MM-DD
  final int durationDays;
  final String status; // active | completed
  final String createdAt;
  final String? updatedAt;

  const ExperimentDefinition({
    required this.id,
    required this.title,
    required this.hypothesis,
    required this.metric,
    required this.goalDirection,
    required this.startDate,
    required this.durationDays,
    required this.status,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'hypothesis': hypothesis,
        'metric': metric,
        'goalDirection': goalDirection,
        'startDate': startDate,
        'durationDays': durationDays,
        'status': status,
        'createdAt': createdAt,
        if (updatedAt != null) 'updatedAt': updatedAt,
      };

  factory ExperimentDefinition.fromJson(Map<String, dynamic> j) =>
      ExperimentDefinition(
        id: j['id']?.toString() ??
            'exp-${DateTime.now().millisecondsSinceEpoch}',
        title: j['title']?.toString() ?? 'Trial',
        hypothesis: j['hypothesis']?.toString() ?? '',
        metric: j['metric']?.toString() ?? 'sleep_duration',
        goalDirection: j['goalDirection']?.toString() ?? 'higher',
        startDate: j['startDate']?.toString() ?? OmniData.todayYmd(),
        durationDays: (j['durationDays'] as num?)?.toInt() ?? 14,
        status: j['status']?.toString() ?? 'active',
        createdAt:
            j['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
        updatedAt: j['updatedAt']?.toString(),
      );

  ExperimentDefinition copyWith({String? status, String? updatedAt}) =>
      ExperimentDefinition(
        id: id,
        title: title,
        hypothesis: hypothesis,
        metric: metric,
        goalDirection: goalDirection,
        startDate: startDate,
        durationDays: durationDays,
        status: status ?? this.status,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

class ExperimentEvaluation {
  final ExperimentDefinition experiment;
  final String endDate;
  final int daysElapsed;
  final int progressPct;
  final int baselineCount;
  final int trialCount;
  final double? baselineMean;
  final double? trialMean;
  final double? delta;
  final double? percentChange;
  final double? cohenD;
  final String confidence;
  final String verdict;
  final String unit;

  const ExperimentEvaluation({
    required this.experiment,
    required this.endDate,
    required this.daysElapsed,
    required this.progressPct,
    required this.baselineCount,
    required this.trialCount,
    required this.baselineMean,
    required this.trialMean,
    required this.delta,
    required this.percentChange,
    required this.cohenD,
    required this.confidence,
    required this.verdict,
    required this.unit,
  });
}

// ─────────────────────────────────────────────────────────────
// 3. LAB DRIFT VELOCITY & DOCTOR VISIT BRIEF
// ─────────────────────────────────────────────────────────────

class LabPoint {
  final String date;
  final double value;

  const LabPoint({required this.date, required this.value});
}

class LabDriftMarker {
  final String key;
  final String testName;
  final String unit;
  final List<LabPoint> points;
  final double latestValue;
  final double? previousValue;
  final double? normalMin;
  final double? normalMax;
  final double? slopePerMonth;
  final double? percentChange;
  final int? projectedDaysToBoundary;
  final String? boundarySide; // high | low
  final String
      status; // out_of_range | drifting_toward_high | drifting_toward_low | stable | single_reading

  const LabDriftMarker({
    required this.key,
    required this.testName,
    required this.unit,
    required this.points,
    required this.latestValue,
    required this.previousValue,
    required this.normalMin,
    required this.normalMax,
    required this.slopePerMonth,
    required this.percentChange,
    required this.projectedDaysToBoundary,
    required this.boundarySide,
    required this.status,
  });
}

class DoctorVisitBrief {
  final String generatedAt;
  final List<Map<String, String>> vitals;
  final List<Map<String, String>> activeMeds;
  final List<LabDriftMarker> labDrifts;
  final List<Map<String, String>> synergyAlerts;
  final List<String> drugCautions;
  final List<Map<String, String>> correlations;
  final List<Map<String, String>> experiments;
  final List<Map<String, String>> organSummaries;
  final List<String> suggestedQuestions;

  const DoctorVisitBrief({
    required this.generatedAt,
    required this.vitals,
    required this.activeMeds,
    required this.labDrifts,
    required this.synergyAlerts,
    required this.drugCautions,
    required this.correlations,
    required this.experiments,
    required this.organSummaries,
    required this.suggestedQuestions,
  });
}

class IntelligenceEngine {
  static double _mean(List<double> xs) =>
      xs.reduce((a, b) => a + b) / xs.length;

  static double _variance(List<double> xs, double avg) {
    if (xs.length < 2) return 0;
    return xs.fold<double>(0, (s, v) => s + (v - avg) * (v - avg)) /
        (xs.length - 1);
  }

  static double _num(dynamic v) {
    if (v is num) return v.toDouble();
    if (v == null) return 0;
    return double.tryParse(v.toString()) ?? 0;
  }

  // ── legacy-compatible helpers (kept for pure math reuse) ──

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
      cohenD =
          pooled > 0 ? delta / pooled : (delta == 0 ? 0 : (delta > 0 ? 2 : -2));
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
      final xs = sorted
          .map((e) => (e.key.millisecondsSinceEpoch - t0) / 86400000.0)
          .toList();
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
        slopePerMonth =
            double.parse((slopePerDay * 30.4375).toStringAsFixed(2));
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

  // ── replay ──

  static List<ReplayEvent> buildReplayEventsFromRaw(
      Map<String, List<Map<String, dynamic>>> sources) {
    final events = <ReplayEvent>[];

    void push({
      required String prefix,
      required dynamic rawId,
      required DateTime time,
      required String category,
      required String organId,
      required String title,
      required String summary,
      required String severity,
      double? numericValue,
      String? titleKey,
      String? summaryKey,
      Map<String, String> params = const {},
    }) {
      final ts = time.millisecondsSinceEpoch;
      events.add(ReplayEvent(
        id: '$prefix-${rawId ?? ts}',
        timestampMs: ts,
        isoDate: time.toIso8601String(),
        category: category,
        organId: organId,
        title: title,
        summary: summary,
        severity: severity,
        numericValue: numericValue,
        titleKey: titleKey,
        summaryKey: summaryKey,
        params: params,
      ));
    }

    final bpList = OmniData.sortedNewest(sources['bp'] ?? const []);
    for (final e in bpList) {
      final ts = OmniData.entryTime(e);
      if (ts == null) continue;
      final sys = _num(e['systolic']).round();
      final dia = _num(e['diastolic']).round();
      if (sys <= 0 || dia <= 0) continue;
      final severity = (sys >= 145 || dia >= 95)
          ? 'critical'
          : (sys >= 135 || dia >= 85)
              ? 'warn'
              : 'normal';
      final pulse = e['pulse'];
      final notes = e['notes']?.toString() ?? '';
      push(
        prefix: 'bp',
        rawId: e['id'],
        time: ts,
        category: 'bp',
        organId: 'heart',
        title: 'BP $sys/$dia mmHg',
        titleKey: 'intel.event_bp_title',
        summary: pulse != null
            ? '${_num(pulse).round()} bpm${notes.isNotEmpty ? ' · $notes' : ''}'
            : notes,
        summaryKey: pulse != null ? 'intel.event_bp_summary' : null,
        params: {
          'systolic': '$sys',
          'diastolic': '$dia',
          if (pulse != null) 'pulse': '${_num(pulse).round()}',
          if (pulse != null) 'notes': notes.isNotEmpty ? ' · $notes' : '',
        },
        severity: severity,
        numericValue: sys.toDouble(),
      );
    }

    final gluList = OmniData.sortedNewest(sources['glucose'] ?? const []);
    for (final e in gluList) {
      final ts = OmniData.entryTime(e);
      if (ts == null) continue;
      final val = OmniData.glucoseMgDl(e);
      if (val <= 0) continue;
      final severity = (val < 70 || val >= 200)
          ? 'critical'
          : (val >= 150 ? 'warn' : 'normal');
      push(
        prefix: 'glu',
        rawId: e['id'],
        time: ts,
        category: 'glucose',
        organId: 'pancreas',
        title: 'Glucose ${val.round()} mg/dL',
        titleKey: 'intel.event_glucose_title',
        summary: (e['context'] ?? e['notes'] ?? '').toString(),
        params: {'value': '${val.round()}'},
        severity: severity,
        numericValue: val,
      );
    }

    final sleepList = OmniData.sortedNewest(sources['sleep'] ?? const []);
    for (final e in sleepList) {
      final ts = OmniData.entryTime(e) ??
          DateTime.tryParse(e['waketime']?.toString() ?? '');
      if (ts == null) continue;
      final dur = OmniData.sleepHours(e) ?? 0;
      final qual = OmniData.sleepQualityPct(e);
      final severity = (dur > 0 && dur < 5.5)
          ? 'critical'
          : ((dur > 0 && dur < 6.5) || (qual != null && qual <= 40))
              ? 'warn'
              : 'normal';
      final notes = e['notes']?.toString() ?? '';
      push(
        prefix: 'slp',
        rawId: e['id'],
        time: ts,
        category: 'sleep',
        organId: 'brain',
        title: 'Sleep ${dur.toStringAsFixed(1)}h',
        titleKey: 'intel.event_sleep_title',
        summary: qual != null
            ? 'Quality ${qual.round()}%${notes.isNotEmpty ? ' · $notes' : ''}'
            : notes,
        summaryKey: qual != null ? 'intel.event_sleep_summary' : null,
        params: {
          'hours': dur.toStringAsFixed(1),
          if (qual != null) 'quality': '${qual.round()}',
          if (qual != null) 'notes': notes.isNotEmpty ? ' · $notes' : '',
        },
        severity: severity,
        numericValue: dur,
      );
    }

    for (final e in sources['water'] ?? const []) {
      final ts = OmniData.entryTime(e);
      if (ts == null) continue;
      final amt = OmniData.waterMl(e);
      if (amt <= 0) continue;
      push(
        prefix: 'h2o',
        rawId: e['id'],
        time: ts,
        category: 'water',
        organId: 'kidneys',
        title: 'Water +${amt.round()} ml',
        titleKey: 'intel.event_water_title',
        summary: e['notes']?.toString() ?? '',
        params: {'amount': '${amt.round()}'},
        severity: 'normal',
        numericValue: amt,
      );
    }

    for (final e in sources['caffeine'] ?? const []) {
      final ts = OmniData.entryTime(e);
      if (ts == null) continue;
      final mg = OmniData.caffeineMg(e);
      if (mg <= 0) continue;
      final severity = mg >= 250 ? 'critical' : (mg >= 150 ? 'warn' : 'normal');
      final hh = ts.hour.toString().padLeft(2, '0');
      final mm = ts.minute.toString().padLeft(2, '0');
      final caffeineName = e['name']?.toString() ?? '';
      push(
        prefix: 'caf',
        rawId: e['id'],
        time: ts,
        category: 'caffeine',
        organId: 'brain',
        title: '${e['name'] ?? 'Caffeine'} · ${mg.round()} mg',
        titleKey: caffeineName.isNotEmpty
            ? 'intel.event_caffeine_title_named'
            : 'intel.event_caffeine_title',
        summary: 'at $hh:$mm',
        summaryKey: 'intel.event_caffeine_summary',
        params: {
          if (caffeineName.isNotEmpty) 'name': caffeineName,
          'mg': '${mg.round()}',
          'time': '$hh:$mm',
        },
        severity: severity,
        numericValue: mg,
      );
    }

    for (final e in sources['food'] ?? const []) {
      final ts = OmniData.entryTime(e);
      if (ts == null) continue;
      final hasName = e['name'] != null || e['meal'] != null;
      final label = (e['name'] ?? e['meal'] ?? 'Meal').toString();
      final carbsVal = e['carbs'] != null ? '${_num(e['carbs']).round()}' : '';
      final calsVal =
          e['calories'] != null ? '${_num(e['calories']).round()}' : '';
      final carbs = carbsVal.isEmpty ? '' : '$carbsVal g';
      final cals = calsVal.isEmpty ? '' : '$calsVal kcal';
      final notes = e['notes']?.toString() ?? '';
      push(
        prefix: 'food',
        rawId: e['id'],
        time: ts,
        category: 'food',
        organId: 'stomach',
        title: label,
        titleKey: hasName ? null : 'intel.event_meal_title',
        summary: [cals, carbs, notes].where((s) => s.isNotEmpty).join(' · '),
        params: {'calories': calsVal, 'carbs': carbsVal, 'notes': notes},
        severity: 'normal',
      );
    }

    for (final e in sources['pills'] ?? const []) {
      final takenDates = <String>[];
      if (e['takenDates'] is List) {
        takenDates.addAll((e['takenDates'] as List).map((x) => x.toString()));
      } else if (e['taken'] == true && e['date'] != null) {
        takenDates.add(e['date'].toString().length >= 10
            ? e['date'].toString().substring(0, 10)
            : e['date'].toString());
      }
      for (final d in takenDates) {
        final ts =
            OmniData.entryTime({'date': d, 'time': e['time'] ?? '09:00'});
        if (ts == null) continue;
        final dosage = e['dosage']?.toString() ?? '';
        final pillName = e['name']?.toString() ?? '';
        final dosageSuffix = dosage.isNotEmpty ? ' ($dosage)' : '';
        push(
          prefix: 'pill',
          rawId: '${e['id'] ?? e['name']}-$d',
          time: ts,
          category: 'pills',
          organId: 'liver',
          title: '${e['name'] ?? 'Supplement'}$dosageSuffix',
          titleKey: pillName.isNotEmpty
              ? 'intel.event_supplement_title_named'
              : 'intel.event_supplement_title',
          summary: e['time'] != null ? 'Logged ${e['time']}' : '',
          summaryKey:
              e['time'] != null ? 'intel.event_supplement_summary' : null,
          params: {
            if (pillName.isNotEmpty) 'name': pillName,
            'dosage': dosageSuffix,
            if (e['time'] != null) 'time': '${e['time']}',
          },
          severity: 'normal',
        );
      }
    }

    for (final e in sources['activity'] ?? const []) {
      final ts = OmniData.entryTime(e);
      if (ts == null) continue;
      final dur = OmniData.activityMin(e);
      final type = e['type']?.toString();
      final hasType = type != null && type.isNotEmpty;
      final intensity = e['intensity']?.toString();
      final hasMin = dur > 0;
      final String actTitleKey;
      if (hasType && hasMin) {
        actTitleKey = 'intel.event_activity_title_named_min';
      } else if (hasType) {
        actTitleKey = 'intel.event_activity_title_named';
      } else if (hasMin) {
        actTitleKey = 'intel.event_activity_title_min';
      } else {
        actTitleKey = 'intel.event_activity_title';
      }
      push(
        prefix: 'act',
        rawId: e['id'],
        time: ts,
        category: 'activity',
        organId: 'muscles',
        title: hasType
            ? '$type${hasMin ? ' · ${dur.round()} min' : ''}'
            : 'Activity${hasMin ? ' · ${dur.round()} min' : ''}',
        titleKey: actTitleKey,
        summary: intensity ?? e['notes']?.toString() ?? '',
        params: {
          if (hasType) 'type': type,
          if (hasMin) 'minutes': '${dur.round()}',
        },
        severity: 'normal',
        numericValue: dur,
      );
    }

    for (final e in sources['skin'] ?? const []) {
      final ts = OmniData.entryTime(e);
      if (ts == null) continue;
      if (e['symptoms'] == null && e['notes'] == null && e['flare'] != true)
        continue;
      final flare = e['flare'] == true;
      push(
        prefix: 'skin',
        rawId: e['id'],
        time: ts,
        category: 'symptom',
        organId: 'skin',
        title: flare ? 'Skin flare' : 'Skin log',
        titleKey: flare
            ? 'intel.event_skin_flare_title'
            : 'intel.event_skin_log_title',
        summary: (e['symptoms'] ?? e['notes'] ?? '').toString(),
        severity: flare ? 'warn' : 'normal',
      );
    }

    for (final e in sources['labs'] ?? const []) {
      final ts = OmniData.entryTime(e);
      if (ts == null) continue;
      final val = _num(e['value']);
      final maxV = e['normalRangeMax'] ?? e['normalMax'];
      final minV = e['normalRangeMin'] ?? e['normalMin'];
      final outHigh = maxV != null && val > _num(maxV);
      final outLow = minV != null && val < _num(minV);
      final labName = e['testName']?.toString() ?? '';
      final labValue = val.toStringAsFixed(val == val.roundToDouble() ? 0 : 1);
      final labUnit = e['unit']?.toString() ?? '';
      push(
        prefix: 'lab',
        rawId: e['id'],
        time: ts,
        category: 'lab',
        organId: 'spleen',
        title: 'Lab: ${e['testName'] ?? 'Result'} $labValue $labUnit'.trim(),
        titleKey: labName.isNotEmpty
            ? 'intel.event_lab_title'
            : 'intel.event_lab_title_default',
        summary: outHigh || outLow
            ? 'Out of reference range'
            : (e['notes']?.toString() ?? ''),
        summaryKey: outHigh || outLow ? 'intel.event_lab_out_of_range' : null,
        params: {
          if (labName.isNotEmpty) 'test': labName,
          'value': labValue,
          'unit': labUnit,
        },
        severity: outHigh || outLow ? 'warn' : 'normal',
        numericValue: val,
      );
    }

    events.sort((a, b) => b.timestampMs.compareTo(a.timestampMs));
    return events;
  }

  static List<ReplayEvent> loadAllReplayEvents() {
    List<Map<String, dynamic>> l(String k) => LocalStore.instance.getList(k);
    return buildReplayEventsFromRaw({
      'bp': l('omni_bp'),
      'glucose': l('omni_glucose'),
      'sleep': l('omni_sleep'),
      'water': l('omni_water'),
      'caffeine': l('omni_caffeine'),
      'food': [...l('omni_meals'), ...l('omni_food')],
      'pills': [...l('omni_pills'), ...l('omni_pill_logs')],
      'activity': l('omni_activity'),
      'labs': l('omni_lab_results'),
      'skin': [...l('omni_skin_daily'), ...l('omni_skin')],
    });
  }

  static List<ReplayEvent> getReplayTriggers(List<ReplayEvent> events,
      {int limit = 16}) {
    final flagged = events.where((e) => e.severity != 'normal').toList();
    if (flagged.length >= 4) return flagged.take(limit).toList();
    final seen = flagged.map((e) => e.id).toSet();
    final rest = events.where((e) => !seen.contains(e.id));
    return [...flagged, ...rest].take(limit).toList();
  }

  static RootCauseReplayResult buildRootCauseReplay(
    List<ReplayEvent> events,
    ReplayEvent trigger, {
    int windowHours = 72,
  }) {
    final windowMs = windowHours * 3600 * 1000;
    final startMs = trigger.timestampMs - windowMs;
    final preceding = events
        .where((e) =>
            e.id != trigger.id &&
            e.timestampMs >= startMs &&
            e.timestampMs <= trigger.timestampMs)
        .toList()
      ..sort((a, b) => b.timestampMs.compareTo(a.timestampMs));

    var caffeineMg = 0.0;
    var waterMl = 0.0;
    var activityMinutes = 0.0;
    var pillsTaken = 0;
    var mealsLogged = 0;
    var warningCount = 0;
    final sleepDurs = <double>[];
    for (final ev in preceding) {
      if (ev.severity != 'normal') warningCount++;
      switch (ev.category) {
        case 'caffeine':
          caffeineMg += ev.numericValue ?? 0;
          break;
        case 'water':
          waterMl += ev.numericValue ?? 0;
          break;
        case 'activity':
          activityMinutes += ev.numericValue ?? 0;
          break;
        case 'pills':
          pillsTaken++;
          break;
        case 'food':
          mealsLogged++;
          break;
        case 'sleep':
          if (ev.numericValue != null && ev.numericValue! > 0)
            sleepDurs.add(ev.numericValue!);
          break;
        default:
          break;
      }
    }
    return RootCauseReplayResult(
      trigger: trigger,
      windowHours: windowHours,
      precedingEvents: preceding,
      summary: ReplaySummary(
        caffeineMg: caffeineMg,
        waterMl: waterMl,
        activityMinutes: activityMinutes,
        pillsTaken: pillsTaken,
        mealsLogged: mealsLogged,
        avgSleepHours: sleepDurs.isEmpty
            ? null
            : double.parse(
                (sleepDurs.reduce((a, b) => a + b) / sleepDurs.length)
                    .toStringAsFixed(1)),
        warningCount: warningCount,
      ),
    );
  }

  // ── N-of-1 experiments ──

  static List<ExperimentDefinition> loadExperiments() {
    return LocalStore.instance
        .getList('omni_experiments')
        .map(ExperimentDefinition.fromJson)
        .toList();
  }

  static Future<void> saveExperiments(List<ExperimentDefinition> list) {
    return LocalStore.instance
        .setList('omni_experiments', list.map((e) => e.toJson()).toList());
  }

  static String addDaysYmd(String ymd, int delta) {
    final parts = ymd
        .substring(0, 10)
        .split('-')
        .map((n) => int.tryParse(n) ?? 0)
        .toList();
    final dt =
        DateTime(parts[0], parts[1], parts[2]).add(Duration(days: delta));
    return OmniData.ymd(dt);
  }

  static int dayDiff(String aYmd, String bYmd) {
    final a = aYmd
        .substring(0, 10)
        .split('-')
        .map((n) => int.tryParse(n) ?? 0)
        .toList();
    final b = bYmd
        .substring(0, 10)
        .split('-')
        .map((n) => int.tryParse(n) ?? 0)
        .toList();
    return DateTime(b[0], b[1], b[2])
        .difference(DateTime(a[0], a[1], a[2]))
        .inDays;
  }

  static Map<String, double> extractDailyMetricSeries(String metric,
      {Map<String, List<Map<String, dynamic>>>? sources}) {
    List<Map<String, dynamic>> l(String k) => sources != null
        ? (sources[k] ?? const [])
        : LocalStore.instance.getList(k);
    final byDay = <String, List<double>>{};

    void push(String date, double val) {
      if (date.length < 10 || val.isNaN || val <= 0) return;
      final key = date.substring(0, 10);
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(key)) return;
      byDay.putIfAbsent(key, () => []).add(val);
    }

    if (metric == 'sleep_duration') {
      for (final e in l('omni_sleep')) {
        push(OmniData.entryDate(e), OmniData.sleepHours(e) ?? 0);
      }
    } else if (metric == 'sleep_quality') {
      for (final e in l('omni_sleep')) {
        push(OmniData.entryDate(e), OmniData.sleepQualityPct(e) ?? 0);
      }
    } else if (metric == 'bp_systolic') {
      for (final e in l('omni_bp')) {
        push(OmniData.entryDate(e), _num(e['systolic']));
      }
    } else if (metric == 'glucose') {
      for (final e in l('omni_glucose')) {
        push(OmniData.entryDate(e), OmniData.glucoseMgDl(e));
      }
    } else if (metric == 'water_ml') {
      final totals = <String, double>{};
      for (final e in l('omni_water')) {
        final k = OmniData.entryDate(e);
        final amt = OmniData.waterMl(e);
        if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(k) && amt > 0)
          totals[k] = (totals[k] ?? 0) + amt;
      }
      return totals;
    } else if (metric == 'activity_min') {
      final totals = <String, double>{};
      for (final e in l('omni_activity')) {
        final k = OmniData.entryDate(e);
        final dur = OmniData.activityMin(e);
        if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(k) && dur > 0)
          totals[k] = (totals[k] ?? 0) + dur;
      }
      return totals;
    }

    final averaged = <String, double>{};
    byDay.forEach(
        (k, vals) => averaged[k] = vals.reduce((a, b) => a + b) / vals.length);
    return averaged;
  }

  static ExperimentEvaluation evaluateExperiment(
    ExperimentDefinition exp,
    String todayYmd, {
    Map<String, double>? seriesOverride,
  }) {
    final series = seriesOverride ?? extractDailyMetricSeries(exp.metric);
    final endDate = addDaysYmd(exp.startDate, exp.durationDays - 1);
    final baselineStart = addDaysYmd(exp.startDate, -exp.durationDays);
    final baselineEnd = addDaysYmd(exp.startDate, -1);

    final baselineVals = <double>[];
    final trialVals = <double>[];
    series.forEach((day, val) {
      if (day.compareTo(baselineStart) >= 0 && day.compareTo(baselineEnd) <= 0)
        baselineVals.add(val);
      if (day.compareTo(exp.startDate) >= 0 &&
          day.compareTo(endDate) <= 0 &&
          day.compareTo(todayYmd) <= 0) {
        trialVals.add(val);
      }
    });

    final daysElapsed = math.max(
        0, math.min(exp.durationDays, dayDiff(exp.startDate, todayYmd) + 1));
    final progressPct =
        (daysElapsed / math.max(1, exp.durationDays) * 100).round();
    final meta = kExperimentMetricMeta[exp.metric] ??
        const ExperimentMetricMeta('Metric', '', 'higher');

    if (baselineVals.isEmpty && trialVals.isEmpty) {
      return ExperimentEvaluation(
        experiment: exp,
        endDate: endDate,
        daysElapsed: daysElapsed,
        progressPct: progressPct,
        baselineCount: 0,
        trialCount: 0,
        baselineMean: null,
        trialMean: null,
        delta: null,
        percentChange: null,
        cohenD: null,
        confidence: 'insufficient',
        verdict: 'collecting',
        unit: meta.unit,
      );
    }

    final bMean = baselineVals.isEmpty ? null : _mean(baselineVals);
    final tMean = trialVals.isEmpty ? null : _mean(trialVals);

    if (bMean == null || tMean == null) {
      return ExperimentEvaluation(
        experiment: exp,
        endDate: endDate,
        daysElapsed: daysElapsed,
        progressPct: progressPct,
        baselineCount: baselineVals.length,
        trialCount: trialVals.length,
        baselineMean:
            bMean == null ? null : double.parse(bMean.toStringAsFixed(1)),
        trialMean:
            tMean == null ? null : double.parse(tMean.toStringAsFixed(1)),
        delta: null,
        percentChange: null,
        cohenD: null,
        confidence: 'insufficient',
        verdict: 'collecting',
        unit: meta.unit,
      );
    }

    final delta = tMean - bMean;
    final percentChange = bMean != 0 ? (delta / bMean.abs()) * 100 : null;
    double? cohenD;
    final bVar = _variance(baselineVals, bMean);
    final tVar = _variance(trialVals, tMean);
    if (baselineVals.length >= 2 && trialVals.length >= 2) {
      final pooled = math.sqrt(
        ((baselineVals.length - 1) * bVar + (trialVals.length - 1) * tVar) /
            (baselineVals.length + trialVals.length - 2),
      );
      cohenD = pooled > 0
          ? delta / pooled
          : (delta.abs() > 0 ? (delta > 0 ? 2 : -2) : 0);
    }

    final absD = cohenD != null ? cohenD.abs() : 0.0;
    final minN = math.min(baselineVals.length, trialVals.length);
    String confidence = 'insufficient';
    if (minN >= 5 && absD >= 0.8) {
      confidence = 'high';
    } else if (minN >= 4 && absD >= 0.5) {
      confidence = 'moderate';
    } else if (minN >= 3) {
      confidence = 'low';
    }

    String verdict = 'neutral';
    if (minN < 2) {
      verdict = 'collecting';
    } else {
      final meaningfulPct =
          percentChange != null ? percentChange.abs() >= 3 : delta.abs() > 0;
      final meaningfulD = cohenD == null || absD >= 0.25;
      if (!meaningfulPct || !meaningfulD) {
        verdict = 'neutral';
      } else if (exp.goalDirection == 'higher') {
        verdict = delta > 0 ? 'improved' : 'worsened';
      } else {
        verdict = delta < 0 ? 'improved' : 'worsened';
      }
    }

    return ExperimentEvaluation(
      experiment: exp,
      endDate: endDate,
      daysElapsed: daysElapsed,
      progressPct: progressPct,
      baselineCount: baselineVals.length,
      trialCount: trialVals.length,
      baselineMean: double.parse(bMean.toStringAsFixed(1)),
      trialMean: double.parse(tMean.toStringAsFixed(1)),
      delta: double.parse(delta.toStringAsFixed(1)),
      percentChange: percentChange != null
          ? double.parse(percentChange.toStringAsFixed(1))
          : null,
      cohenD: cohenD != null ? double.parse(cohenD.toStringAsFixed(2)) : null,
      confidence: confidence,
      verdict: verdict,
      unit: meta.unit,
    );
  }

  // ── lab drift & doctor brief ──

  static List<LabDriftMarker> analyzeLabDrift(
      List<Map<String, dynamic>> results) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final r in results) {
      final name = r['testName']?.toString().trim() ?? '';
      if (name.isEmpty || r['value'] == null) continue;
      groups.putIfAbsent(name.toLowerCase(), () => []).add(r);
    }

    final out = <LabDriftMarker>[];
    groups.forEach((key, list) {
      final sorted = [...list]..sort((a, b) {
          final da = OmniData.entryDate(a);
          final db = OmniData.entryDate(b);
          return da.compareTo(db);
        });
      final latest = sorted.last;
      final prev = sorted.length >= 2 ? sorted[sorted.length - 2] : null;
      double? normalMin;
      double? normalMax;
      for (final x in sorted.reversed) {
        final mn = x['normalRangeMin'] ?? x['normalMin'];
        final mx = x['normalRangeMax'] ?? x['normalMax'];
        if (normalMin == null && mn != null) normalMin = _num(mn);
        if (normalMax == null && mx != null) normalMax = _num(mx);
      }
      final latestVal = _num(latest['value']);
      final isOutHigh = normalMax != null && latestVal > normalMax;
      final isOutLow = normalMin != null && latestVal < normalMin;

      double? slopePerMonth;
      double? percentChange;
      int? projectedDays;
      String? boundarySide;

      if (sorted.length >= 2) {
        final dates = sorted
            .map((e) => DateTime.tryParse(OmniData.entryDate(e)))
            .toList();
        final valid = dates.every((d) => d != null);
        if (valid) {
          final t0 = dates.first!.millisecondsSinceEpoch;
          final xs = dates
              .map((d) => (d!.millisecondsSinceEpoch - t0) / 86400000.0)
              .toList();
          final ys = sorted.map((e) => _num(e['value'])).toList();
          final spanDays = xs.last - xs.first;
          percentChange = ys.first != 0
              ? double.parse((((latestVal - ys.first) / ys.first.abs()) * 100)
                  .toStringAsFixed(1))
              : null;
          if (spanDays >= 1) {
            final xMean = _mean(xs);
            final yMean = _mean(ys);
            double num = 0, den = 0;
            for (var i = 0; i < xs.length; i++) {
              num += (xs[i] - xMean) * (ys[i] - yMean);
              den += (xs[i] - xMean) * (xs[i] - xMean);
            }
            final slopePerDay = den > 0 ? num / den : 0.0;
            slopePerMonth =
                double.parse((slopePerDay * 30.4375).toStringAsFixed(2));
            if (!isOutHigh && !isOutLow && slopePerDay.abs() > 1e-6) {
              if (slopePerDay > 0 && normalMax != null) {
                final days = (normalMax - latestVal) / slopePerDay;
                if (days > 0 && days <= 730) {
                  projectedDays = days.round();
                  boundarySide = 'high';
                }
              } else if (slopePerDay < 0 && normalMin != null) {
                final days = (latestVal - normalMin) / slopePerDay.abs();
                if (days > 0 && days <= 730) {
                  projectedDays = days.round();
                  boundarySide = 'low';
                }
              }
            }
          }
        }
      }

      String status = sorted.length < 2 ? 'single_reading' : 'stable';
      if (isOutHigh || isOutLow) {
        status = 'out_of_range';
      } else if (projectedDays != null && projectedDays <= 365) {
        status = boundarySide == 'high'
            ? 'drifting_toward_high'
            : 'drifting_toward_low';
      }

      out.add(LabDriftMarker(
        key: key,
        testName: latest['testName']?.toString() ?? key,
        unit: latest['unit']?.toString() ?? '',
        points: sorted
            .map((p) =>
                LabPoint(date: OmniData.entryDate(p), value: _num(p['value'])))
            .toList(),
        latestValue: latestVal,
        previousValue: prev == null ? null : _num(prev['value']),
        normalMin: normalMin,
        normalMax: normalMax,
        slopePerMonth: slopePerMonth,
        percentChange: percentChange,
        projectedDaysToBoundary: projectedDays,
        boundarySide: boundarySide,
        status: status,
      ));
    });

    int priority(String status) {
      switch (status) {
        case 'out_of_range':
          return 0;
        case 'drifting_toward_high':
        case 'drifting_toward_low':
          return 1;
        case 'stable':
          return 2;
        default:
          return 3;
      }
    }

    out.sort((a, b) {
      final p = priority(a.status).compareTo(priority(b.status));
      return p != 0 ? p : a.testName.compareTo(b.testName);
    });
    return out;
  }

  static String _stamp(DateTime? dt) {
    if (dt == null) return '';
    final l = dt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${l.year.toString().padLeft(4, '0')}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
  }

  static String _entryStamp(Map<String, dynamic>? e) =>
      e == null ? '' : _stamp(OmniData.entryTime(e));

  static DoctorVisitBrief buildDoctorVisitBrief(String todayYmd) {
    final data = OmniData.loadSynergyInput();
    final report = SynergyEngine.compute(data: data);
    final bp = OmniData.sortedNewest(data['bp'] ?? const []);
    final glucose = OmniData.sortedNewest(data['glucose'] ?? const []);
    final sleep = OmniData.sortedNewest(data['sleep'] ?? const []);
    final weight = OmniData.sortedNewest(data['weight'] ?? const []);
    final pills = data['pills'] ?? const [];
    final labs = data['labs'] ?? const [];

    final gallbladder = LocalStore.instance.getList('omni_gallbladder');
    final spleen = LocalStore.instance.getList('omni_spleen');
    final largeIntestine = LocalStore.instance.getList('omni_large_intestine');
    final smallIntestine = LocalStore.instance.getList('omni_small_intestine');
    final lungs = LocalStore.instance.getList('omni_lungs');
    final skinWounds = LocalStore.instance.getList('omni_skin_wounds');
    final teethIssues = LocalStore.instance.getList('omni_teeth_issues');

    final generatedStamp = _stamp(DateTime.now());
    final vitals = <Map<String, String>>[];
    if (bp.isNotEmpty) {
      vitals.add({
        'label': 'Latest Blood Pressure',
        'value':
            '${_num(bp.first['systolic']).round()}/${_num(bp.first['diastolic']).round()} mmHg',
        'at': _entryStamp(bp.first),
      });
    }
    if (glucose.isNotEmpty) {
      vitals.add({
        'label': 'Latest Blood Glucose',
        'value': '${OmniData.glucoseMgDl(glucose.first).round()} mg/dL',
        'at': _entryStamp(glucose.first),
      });
    }
    if (sleep.isNotEmpty) {
      final h = OmniData.sleepHours(sleep.first);
      if (h != null) {
        vitals.add({
          'label': 'Recent Sleep',
          'value': '${h.toStringAsFixed(1)} h',
          'at': _entryStamp(sleep.first)
        });
      }
    }
    if (weight.isNotEmpty) {
      vitals.add({
        'label': 'Latest Weight',
        'value': '${OmniData.weightKg(weight.first).toStringAsFixed(1)} kg',
        'at': _entryStamp(weight.first),
      });
    }

    final activeMeds = <Map<String, String>>[];
    for (final p in pills) {
      final name = p['name']?.toString() ?? '';
      if (name.isEmpty) continue;
      final remaining = p['remainingStock'] != null
          ? ' (Stock: ${p['remainingStock']} left)'
          : '';
      activeMeds.add({
        'name': name,
        'dosage': '${p['dosage'] ?? ''}$remaining',
        'at': _entryStamp(p),
      });
    }

    final organSummaries = <Map<String, String>>[];
    void addOrgan(
        String label, String detail, List<Map<String, dynamic>> source) {
      if (source.isEmpty) return;
      final latest = OmniData.sortedNewest(source).first;
      organSummaries
          .add({'label': label, 'detail': detail, 'at': _entryStamp(latest)});
    }

    if (glucose.isNotEmpty) {
      final latest = glucose.first;
      final mg = OmniData.glucoseMgDl(latest).round();
      final range = mg < 70
          ? 'LOW (hypoglycemia range)'
          : mg > 180
              ? 'HIGH (critical range)'
              : mg > 140
                  ? 'HIGH (above target)'
                  : mg < 80
                      ? 'LOW (near lower limit)'
                      : 'in range';
      final recent = glucose.take(14).map(OmniData.glucoseMgDl).toList();
      final avg = recent.isEmpty
          ? mg
          : (recent.reduce((a, b) => a + b) / recent.length).round();
      addOrgan(
          'Pancreas / Glucose',
          'Latest $mg mg/dL - $range; 14-reading average $avg mg/dL; ${glucose.length} readings logged',
          glucose);
    }
    if (gallbladder.isNotEmpty) {
      final latest = OmniData.sortedNewest(gallbladder).first;
      addOrgan(
          'Gallbladder',
          'RUQ Pain ${latest['ruqPain']}/5, Fatty Tolerance: ${latest['fattyTolerance']}, Stool Color: ${latest['stoolColor']}',
          gallbladder);
    }
    if (spleen.isNotEmpty) {
      final latest = OmniData.sortedNewest(spleen).first;
      addOrgan(
          'Spleen',
          'LUQ Pain ${latest['upperLeftPain']}/5, Fullness: ${latest['abdominalFullness'] == true ? 'Yes' : 'No'}',
          spleen);
    }
    if (largeIntestine.isNotEmpty) {
      final latest = OmniData.sortedNewest(largeIntestine).first;
      addOrgan(
          'Large Intestine',
          'Bristol Type ${latest['bristolType']}, Bloating ${latest['bloatingSeverity']}/5',
          largeIntestine);
    }
    if (smallIntestine.isNotEmpty) {
      final latest = OmniData.sortedNewest(smallIntestine).first;
      addOrgan(
          'Small Intestine',
          'Malabsorption Score ${latest['malabsorptionScore']}/5, Brain Fog: ${latest['brainFog'] == true ? 'Yes' : 'No'}',
          smallIntestine);
    }
    if (lungs.isNotEmpty) {
      final latest = OmniData.sortedNewest(lungs).first;
      addOrgan(
          'Lungs',
          'SpO2 ${latest['oxygenSaturation'] ?? '—'}%, Resting Breath ${latest['restingBreathRate'] ?? '—'} bpm, Smoking: ${latest['smokingStatus']}',
          lungs);
    }
    if (skinWounds.isNotEmpty) {
      addOrgan(
          'Skin & Wounds',
          '${skinWounds.length} wound(s) tracked with healing progress',
          skinWounds);
    }
    if (teethIssues.isNotEmpty) {
      addOrgan(
          'Dental',
          '${teethIssues.length} flagged tooth issue(s) on 32-tooth map',
          teethIssues);
    }

    final labDrifts = analyzeLabDrift(labs);
    final synergyAlerts = report.insights
        .map((i) => {
              'title': i.title,
              'category': i.category,
              'description': i.description,
              'action': i.actionableStep,
              'organ': i.primaryOrgan,
              'titleKey': i.titleKey,
              'descKey': i.descKey,
              'actionKey': i.actionKey,
              'at': generatedStamp,
              ...i.params.map((k, v) => MapEntry(k, v.toString())),
            })
        .toList();
    final drugCautions = report.activeInteractions
        .map((i) =>
            '${i.fallbackText}${i.matchedItems.isNotEmpty ? ' (${i.matchedItems.join(', ')})' : ''}')
        .toList();
    final correlations = report.correlations
        .map((c) => {
              'label': '${c.metricA} <-> ${c.metricB}',
              'delta':
                  '${c.deltaValue >= 0 ? '+' : ''}${c.deltaValue}${c.deltaUnit}',
              'summary': c.fallbackSummary,
              'at': generatedStamp,
            })
        .toList();

    final experiments = <Map<String, String>>[];
    for (final exp in loadExperiments()) {
      final ev = evaluateExperiment(exp, todayYmd);
      final deltaText = ev.delta != null
          ? '${ev.delta! >= 0 ? '+' : ''}${ev.delta}${ev.unit}${ev.percentChange != null ? ' (${ev.percentChange! >= 0 ? '+' : ''}${ev.percentChange}%)' : ''}'
          : '${ev.trialCount}/${exp.durationDays}d logged';
      experiments.add({
        'title': exp.title,
        'verdict': ev.verdict,
        'deltaText': deltaText,
        'startDate': exp.startDate
      });
    }

    final suggestedQuestions = <String>[];
    for (final a
        in synergyAlerts.where((a) => a['category'] == 'critical').take(3)) {
      suggestedQuestions.add(
        'My records flag: ${a['title']} (${a['description']}). What should we check or change?',
      );
    }
    for (final a
        in synergyAlerts.where((a) => a['category'] != 'critical').take(2)) {
      suggestedQuestions.add(
        'My records flag: ${a['title']} (${a['description']}). Is this something to watch?',
      );
    }
    for (final m
        in labDrifts.where((d) => d.status == 'out_of_range').take(2)) {
      suggestedQuestions.add(
        'My latest ${m.testName} is ${m.latestValue} ${m.unit} (outside reference range). Should we retest or adjust my plan?',
      );
    }
    for (final m in labDrifts
        .where((d) =>
            d.status == 'drifting_toward_high' ||
            d.status == 'drifting_toward_low')
        .take(2)) {
      final dir = m.boundarySide == 'high' ? 'upper' : 'lower';
      suggestedQuestions.add(
        '${m.testName} is trending toward the $dir limit (${m.slopePerMonth != null && m.slopePerMonth! > 0 ? '+' : ''}${m.slopePerMonth} ${m.unit}/mo, ~${m.projectedDaysToBoundary} days at current pace). What preventive step makes sense now?',
      );
    }
    if (drugCautions.isNotEmpty) {
      suggestedQuestions.add(
        'Can we review optimal spacing for my active supplements/medications (${drugCautions.length} timing interaction(s) flagged)?',
      );
    }
    if (bp.isNotEmpty && _num(bp.first['systolic']) >= 135) {
      suggestedQuestions.add(
        'My latest logged blood pressure is ${_num(bp.first['systolic']).round()}/${_num(bp.first['diastolic']).round()} mmHg. Should I run a structured 7-day AM/PM cuff check?',
      );
    }
    if (suggestedQuestions.isEmpty) {
      suggestedQuestions.add(
          'Based on my current trend stability, what routine lab panel interval do you recommend next?');
    }

    return DoctorVisitBrief(
      generatedAt: DateTime.now().toIso8601String(),
      vitals: vitals,
      activeMeds: activeMeds,
      labDrifts: labDrifts,
      synergyAlerts: synergyAlerts,
      drugCautions: drugCautions,
      correlations: correlations,
      experiments: experiments,
      organSummaries: organSummaries,
      suggestedQuestions: suggestedQuestions,
    );
  }

  static String formatVisitBriefMarkdown(DoctorVisitBrief brief) {
    final generated = brief.generatedAt.length >= 16
        ? brief.generatedAt.substring(0, 16).replaceFirst('T', ' ')
        : brief.generatedAt;
    final lines = <String>[
      '# Omni - Pre-Appointment Health Brief',
      'Generated locally: $generated',
      '',
      '## Abnormal Findings & Cascade Alerts',
    ];
    if (brief.synergyAlerts.isEmpty) {
      lines.add('- No active cascade alerts.');
    } else {
      for (final a in brief.synergyAlerts) {
        final cat = (a['category'] ?? 'warning').toString().toUpperCase();
        final at = a['at'] ?? '';
        lines.add(
            '- **[$cat] ${a['title']}** (${a['organ'] ?? ''})${at.toString().isNotEmpty ? ' · $at' : ''}');
        if ((a['description'] ?? '').toString().isNotEmpty)
          lines.add('  - ${a['description']}');
        if ((a['action'] ?? '').toString().isNotEmpty)
          lines.add('  - Action: ${a['action']}');
      }
    }
    lines.addAll(['', '## Latest Vitals']);
    if (brief.vitals.isEmpty) {
      lines.add('- No vitals logged yet.');
    } else {
      for (final v in brief.vitals) {
        final at = v['at'] ?? '';
        lines.add(
            '- **${v['label']}:** ${v['value']}${at.toString().isNotEmpty ? ' ($at)' : ''}');
      }
    }
    lines.addAll(['', '## Active Medications & Supplement Stock Status']);
    if (brief.activeMeds.isEmpty) {
      lines.add('- None listed.');
    } else {
      for (final m in brief.activeMeds) {
        final dosage = m['dosage'] ?? '';
        final at = m['at'] ?? '';
        lines.add(
            '- ${m['name']}${dosage.isNotEmpty ? ' - $dosage' : ''}${at.toString().isNotEmpty ? ' ($at)' : ''}');
      }
    }
    if (brief.organSummaries.isNotEmpty) {
      lines.addAll(['', '## Organ & System Status Summaries']);
      for (final os in brief.organSummaries) {
        final at = os['at'] ?? '';
        lines.add(
            '- **${os['label']}:** ${os['detail']}${at.toString().isNotEmpty ? ' ($at)' : ''}');
      }
    }
    lines.addAll(['', '## Lab Drift Velocity']);
    if (brief.labDrifts.isEmpty) {
      lines.add('- No lab results recorded.');
    } else {
      for (final d in brief.labDrifts) {
        final trend = d.slopePerMonth != null
            ? ' (${d.slopePerMonth! >= 0 ? '+' : ''}${d.slopePerMonth} ${d.unit}/mo)'
            : '';
        final proj = d.projectedDaysToBoundary != null
            ? ' · ~${d.projectedDaysToBoundary}d to ${d.boundarySide} limit'
            : '';
        final at = d.points.isNotEmpty ? d.points.last.date : '';
        lines.add(
            '- **${d.testName}:** ${d.latestValue} ${d.unit}$trend$proj [${d.status}]${at.isNotEmpty ? ' · latest $at' : ''}');
      }
    }
    if (brief.drugCautions.isNotEmpty) {
      lines.addAll(['', '## Medication & Nutrient Timing Notes']);
      for (final c in brief.drugCautions) {
        lines.add('- $c');
      }
    }
    if (brief.correlations.isNotEmpty) {
      lines.addAll(['', '## Empirical Personal Correlations']);
      for (final c in brief.correlations) {
        final summary = c['summary'] ?? '';
        lines.add(
            '- **${c['label']}:** ${c['delta']}${summary.toString().isNotEmpty ? ' - $summary' : ''}');
      }
    }
    if (brief.experiments.isNotEmpty) {
      lines.addAll(['', '## N-of-1 Self-Experiments']);
      for (final e in brief.experiments) {
        final start = e['startDate'] ?? '';
        lines.add(
            '- **${e['title']}:** ${e['verdict']} (${e['deltaText']})${start.toString().isNotEmpty ? ' · started $start' : ''}');
      }
    }
    lines.addAll(['', '## Questions to Ask My Doctor']);
    for (var i = 0; i < brief.suggestedQuestions.length; i++) {
      lines.add('${i + 1}. ${brief.suggestedQuestions[i]}');
    }
    return lines.join('\n');
  }
}

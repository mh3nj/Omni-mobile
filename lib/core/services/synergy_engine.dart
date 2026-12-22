import 'dart:math' as math;

import '../storage/omni_data.dart';

/// Pure Dart port of the web/desktop `synergyEngine.ts` (v3.1):
/// - honest data coverage (no fabricated vitals)
/// - exponential caffeine elimination curve with configurable half-life
/// - real drug/nutrient interaction checks from logged items
/// - offline personal correlations across logged history
/// - 20-organ load map used by the body map and synergy dashboard
class SynergyInsight {
  final String id;
  final String category; // critical | warning
  final String title;
  final String description;
  final String primaryOrgan;
  final String? secondaryOrgan;
  final String actionableStep;
  final int scoreImpact;
  final Map<String, String> params;

  const SynergyInsight({
    required this.id,
    required this.category,
    required this.title,
    required this.description,
    required this.primaryOrgan,
    this.secondaryOrgan,
    required this.actionableStep,
    required this.scoreImpact,
    this.params = const {},
  });

  String get titleKey => 'synergy.insight_${id}_title';
  String get descKey => 'synergy.insight_${id}_desc';
  String get actionKey => 'synergy.insight_${id}_action';
}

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

class ActiveInteractionWarning {
  final String id;
  final String ruleKey;
  final String fallbackText;
  final List<String> matchedItems;

  const ActiveInteractionWarning({
    required this.id,
    required this.ruleKey,
    required this.fallbackText,
    required this.matchedItems,
  });
}

class PersonalCorrelation {
  final String id;
  final String metricA;
  final String metricB;
  final int daysCompared;
  final String direction; // positive | negative | neutral
  final num deltaValue;
  final String deltaUnit;
  final String summaryKey;
  final String fallbackSummary;

  const PersonalCorrelation({
    required this.id,
    required this.metricA,
    required this.metricB,
    required this.daysCompared,
    required this.direction,
    required this.deltaValue,
    required this.deltaUnit,
    required this.summaryKey,
    required this.fallbackSummary,
  });
}

class OrganLoad {
  final double strainPercent;
  final String status; // green | yellow | red
  final bool hasData;

  const OrganLoad({required this.strainPercent, required this.status, required this.hasData});
}

class SynergySnapshot {
  final int? overallScore;
  final int dataCoverageCount;
  final int dataCoverageTotal;
  final bool hasAnyData;
  final List<SynergyInsight> insights;
  final List<PersonalCorrelation> correlations;
  final int currentCaffeineMg;
  final int bedtimeCaffeineMg;
  final double halfLifeHours;
  final int bedtimeHour;
  final bool caffeineWarning;
  final List<CaffeineCurvePoint> decayCurve;
  final List<ActiveInteractionWarning> activeInteractions;
  final Map<String, OrganLoad> organLoadMap;

  const SynergySnapshot({
    required this.overallScore,
    required this.dataCoverageCount,
    required this.dataCoverageTotal,
    required this.hasAnyData,
    required this.insights,
    required this.correlations,
    required this.currentCaffeineMg,
    required this.bedtimeCaffeineMg,
    required this.halfLifeHours,
    required this.bedtimeHour,
    required this.caffeineWarning,
    required this.decayCurve,
    required this.activeInteractions,
    required this.organLoadMap,
  });
}

class SynergyEngine {
  static double _num(dynamic v) {
    if (v is num) return v.toDouble();
    if (v == null) return 0;
    return double.tryParse(v.toString()) ?? 0;
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  static List<Map<String, dynamic>> _newest(List<Map<String, dynamic>>? list) =>
      OmniData.sortedNewest(list ?? const []);

  static List<CaffeineCurvePoint> _curve(
    List<Map<String, dynamic>> logs,
    double halfLife,
    int bedtimeHour,
    DateTime now,
  ) {
    final nowMs = now.millisecondsSinceEpoch;
    final currentHourFloat = now.hour + now.minute / 60.0;
    var hoursToBed = bedtimeHour - currentHourFloat;
    if (hoursToBed < 0) hoursToBed += 24;
    if (hoursToBed > 18) hoursToBed = 0;

    final parsedLogs = <MapEntry<int, double>>[];
    for (final log in logs) {
      final dt = OmniData.entryTime(log);
      if (dt == null) continue;
      final mg = OmniData.caffeineMg(log);
      if (mg > 0) parsedLogs.add(MapEntry(dt.millisecondsSinceEpoch, mg));
    }

    int evalAtOffset(double offsetHours) {
      var total = 0.0;
      final targetMs = nowMs + (offsetHours * 3600000).round();
      for (final entry in parsedLogs) {
        final elapsedH = (targetMs - entry.key) / 3600000.0;
        if (elapsedH >= 0 && elapsedH < 48) {
          total += entry.value * math.pow(0.5, elapsedH / halfLife);
        }
      }
      return total.round();
    }

    final bedtimeOffsetRounded = hoursToBed.round();
    return List.generate(13, (h) {
      final dt = now.add(Duration(hours: h));
      return CaffeineCurvePoint(
        hourOffset: h,
        clockLabel: '${_two(dt.hour)}:00',
        mgRemaining: evalAtOffset(h.toDouble()),
        isBedtime: h == bedtimeOffsetRounded && hoursToBed <= 12,
      );
    });
  }

  static List<ActiveInteractionWarning> _detectInteractions(
    List<Map<String, dynamic>> pills,
    List<Map<String, dynamic>> pillLogs,
    List<Map<String, dynamic>> caffeine,
    List<Map<String, dynamic>> food,
    String today,
  ) {
    final warnings = <ActiveInteractionWarning>[];
    final pillNamesToday = <String>[];
    for (final p in [...pills, ...pillLogs]) {
      final name = (p['name'] ?? p['medication'] ?? p['supplement'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      final d = OmniData.entryDate(p);
      if (d.isEmpty || d == today) pillNamesToday.add(name.toLowerCase());
    }

    final hasCaffeineToday =
        caffeine.any((c) => OmniData.entryDate(c) == today && OmniData.caffeineMg(c) > 0);
    final hasTeaOrCoffeeFood = food.any((f) {
      if (OmniData.entryDate(f) != today) return false;
      final n = (f['name'] ?? f['item'] ?? '').toString().toLowerCase();
      return RegExp(r'\b(coffee|espresso|tea|matcha|caffeine)\b').hasMatch(n);
    });
    final hasStimulantToday = hasCaffeineToday || hasTeaOrCoffeeFood;

    bool matches(String pattern) =>
        pillNamesToday.any((n) => RegExp(pattern, caseSensitive: false).hasMatch(n));

    final hasIron = matches(r'(iron|ferrous|ferritin|\bfe\b|demir|آهن|eisen|حديد)');
    final hasCalcium = matches(r'(calcium|\bca\b|kalsiyum|کلسیم|kalzium|كالسيوم)');
    final hasMagnesium = matches(r'(magnesium|\bmg\b|magnezyum|منیزیم|مغنيسيوم)');
    final hasThyroid = matches(r'(levothyroxine|synthroid|thyroid|euthyrox|تیروئید)');
    final hasZinc = matches(r'(zinc|\bzn\b|çinko|روی|zink|زنك)');

    if (hasIron && hasStimulantToday) {
      warnings.add(const ActiveInteractionWarning(
        id: 'iron_caffeine',
        ruleKey: 'synergy.drug_rule_iron_coffee',
        fallbackText:
            'Iron + Coffee/Tea: Polyphenols inhibit non-heme iron absorption by up to 60%. Separate by 2 hours.',
        matchedItems: ['Iron', 'Caffeine'],
      ));
    }
    if (hasCalcium && hasMagnesium) {
      warnings.add(const ActiveInteractionWarning(
        id: 'calcium_magnesium',
        ruleKey: 'synergy.drug_rule_calcium_magnesium',
        fallbackText:
            'Calcium + Magnesium: High-dose calcium competes for intestinal absorption channels. Stagger doses.',
        matchedItems: ['Calcium', 'Magnesium'],
      ));
    }
    if (hasThyroid && (hasStimulantToday || hasCalcium || hasIron)) {
      warnings.add(const ActiveInteractionWarning(
        id: 'thyroid_timing',
        ruleKey: 'synergy.drug_rule_thyroid',
        fallbackText:
            'Thyroid Medication: Coffee, calcium, and iron reduce levothyroxine absorption. Wait 30-60 min (4h for iron/calcium).',
        matchedItems: ['Thyroid Med'],
      ));
    }
    if (hasZinc && hasIron) {
      warnings.add(const ActiveInteractionWarning(
        id: 'zinc_iron',
        ruleKey: 'synergy.drug_rule_zinc_iron',
        fallbackText:
            'Zinc + Iron: Compete for DMT1 intestinal transport when taken together. Separate doses by 2+ hours.',
        matchedItems: ['Zinc', 'Iron'],
      ));
    }
    return warnings;
  }

  static List<PersonalCorrelation> _correlations(Map<String, List<Map<String, dynamic>>> data) {
    final out = <PersonalCorrelation>[];
    final sleep = data['sleep'] ?? const [];
    final caffeine = data['caffeine'] ?? const [];
    final water = data['water'] ?? const [];
    final activity = data['activity'] ?? const [];
    final glucose = data['glucose'] ?? const [];

    final sleepByDate = <String, Map<String, double>>{};
    for (final s in sleep) {
      final d = OmniData.entryDate(s);
      final dur = OmniData.sleepHours(s) ?? 0;
      if (d.isNotEmpty && dur > 0) {
        sleepByDate[d] = {'duration': dur, 'quality': OmniData.sleepQualityPct(s) ?? 0};
      }
    }

    final cafByDate = <String, double>{};
    for (final c in caffeine) {
      final d = OmniData.entryDate(c);
      if (d.isEmpty) continue;
      cafByDate[d] = (cafByDate[d] ?? 0) + OmniData.caffeineMg(c);
    }

    final waterByDate = <String, double>{};
    for (final w in water) {
      final d = OmniData.entryDate(w);
      if (d.isEmpty) continue;
      waterByDate[d] = (waterByDate[d] ?? 0) + OmniData.waterMl(w);
    }

    final activeByDate = <String, double>{};
    for (final a in activity) {
      final d = OmniData.entryDate(a);
      if (d.isEmpty) continue;
      activeByDate[d] = (activeByDate[d] ?? 0) + OmniData.activityMin(a);
    }

    final gluByDate = <String, List<double>>{};
    for (final g in glucose) {
      final d = OmniData.entryDate(g);
      final v = OmniData.glucoseMgDl(g);
      if (d.isEmpty || v <= 0) continue;
      gluByDate.putIfAbsent(d, () => []).add(v);
    }

    // 1. Caffeine days vs low caffeine days -> sleep quality / duration
    final highCafSleep = <double>[];
    final lowCafSleep = <double>[];
    for (final entry in sleepByDate.entries) {
      final caf = cafByDate[entry.key] ?? 0;
      final s = entry.value;
      final metric = (s['quality'] ?? 0) > 0 ? s['quality']! : (s['duration'] ?? 0) * 12;
      if (caf >= 150) {
        highCafSleep.add(metric);
      } else {
        lowCafSleep.add(metric);
      }
    }
    if (highCafSleep.length >= 2 && lowCafSleep.length >= 2) {
      final avgHigh = highCafSleep.reduce((a, b) => a + b) / highCafSleep.length;
      final avgLow = lowCafSleep.reduce((a, b) => a + b) / lowCafSleep.length;
      final delta = (avgHigh - avgLow).round();
      out.add(PersonalCorrelation(
        id: 'caf_vs_sleep',
        metricA: 'caffeine',
        metricB: 'sleep',
        daysCompared: highCafSleep.length + lowCafSleep.length,
        direction: delta < -3 ? 'negative' : (delta > 3 ? 'positive' : 'neutral'),
        deltaValue: delta,
        deltaUnit: '%',
        summaryKey: 'synergy.corr_caffeine_sleep',
        fallbackSummary:
            'High caffeine days (>=150mg) correlate with ${delta >= 0 ? '+' : ''}$delta% sleep quality vs low-caffeine days.',
      ));
    }

    // 2. Hydration (>=2000ml) vs sleep duration
    final highHydSleep = <double>[];
    final lowHydSleep = <double>[];
    for (final entry in sleepByDate.entries) {
      final w = waterByDate[entry.key];
      if (w == null) continue;
      if (w >= 2000) {
        highHydSleep.add(entry.value['duration'] ?? 0);
      } else {
        lowHydSleep.add(entry.value['duration'] ?? 0);
      }
    }
    if (highHydSleep.length >= 2 && lowHydSleep.length >= 2) {
      final avgHigh = highHydSleep.reduce((a, b) => a + b) / highHydSleep.length;
      final avgLow = lowHydSleep.reduce((a, b) => a + b) / lowHydSleep.length;
      final delta = double.parse((avgHigh - avgLow).toStringAsFixed(1));
      out.add(PersonalCorrelation(
        id: 'water_vs_sleep',
        metricA: 'water',
        metricB: 'sleep',
        daysCompared: highHydSleep.length + lowHydSleep.length,
        direction: delta > 0.2 ? 'positive' : (delta < -0.2 ? 'negative' : 'neutral'),
        deltaValue: delta,
        deltaUnit: 'h',
        summaryKey: 'synergy.corr_water_sleep',
        fallbackSummary: 'Days reaching >=2L hydration average ${delta >= 0 ? '+' : ''}${delta}h sleep difference.',
      ));
    }

    // 3. Active days (>=20m) vs average glucose
    final activeGlu = <double>[];
    final restGlu = <double>[];
    for (final entry in gluByDate.entries) {
      final vals = entry.value;
      final avg = vals.reduce((a, b) => a + b) / vals.length;
      if ((activeByDate[entry.key] ?? 0) >= 20) {
        activeGlu.add(avg);
      } else {
        restGlu.add(avg);
      }
    }
    if (activeGlu.length >= 2 && restGlu.length >= 2) {
      final avgAct = activeGlu.reduce((a, b) => a + b) / activeGlu.length;
      final avgRest = restGlu.reduce((a, b) => a + b) / restGlu.length;
      final delta = (avgAct - avgRest).round();
      out.add(PersonalCorrelation(
        id: 'activity_vs_glucose',
        metricA: 'activity',
        metricB: 'glucose',
        daysCompared: activeGlu.length + restGlu.length,
        direction: delta < -3 ? 'positive' : (delta > 3 ? 'negative' : 'neutral'),
        deltaValue: delta,
        deltaUnit: 'mg/dL',
        summaryKey: 'synergy.corr_activity_glucose',
        fallbackSummary: 'Active days (>=20 min) average ${delta >= 0 ? '+' : ''}$delta mg/dL glucose vs rest days.',
      ));
    }

    return out;
  }

  static SynergySnapshot compute({
    required Map<String, List<Map<String, dynamic>>> data,
    double halfLifeHours = 5.7,
    int bedtimeHour = 23,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final today = OmniData.todayYmd(now);
    final halfLife = halfLifeHours.clamp(2.0, 12.0);
    final bedHour = bedtimeHour.clamp(0, 23);

    final caffeineLogs = data['caffeine'] ?? const [];
    final waterLogs = data['water'] ?? const [];
    final bpReadings = _newest(data['bp']);
    final glucoseReadings = _newest(data['glucose']);
    final sleepLogs = _newest(data['sleep']);
    final activityLogs = data['activity'] ?? const [];
    final saltLogs = data['saltSugar'] ?? const [];
    final foodLogs = data['food'] ?? const [];

    final hasCaffeine = caffeineLogs.isNotEmpty;
    final hasWaterToday = waterLogs.any((e) => OmniData.entryDate(e) == today);
    final hasBP = bpReadings.isNotEmpty;
    final hasGlucose = glucoseReadings.isNotEmpty;
    final hasSleep = sleepLogs.isNotEmpty;
    final hasActivity = activityLogs.isNotEmpty;

    final coverageChecks = [hasWaterToday, hasBP, hasGlucose, hasSleep, hasActivity];
    final dataCoverageCount = coverageChecks.where((v) => v).length;
    final hasAnyData = dataCoverageCount > 0 ||
        hasCaffeine ||
        saltLogs.isNotEmpty ||
        (data['pills']?.isNotEmpty ?? false) ||
        foodLogs.isNotEmpty;

    final insights = <SynergyInsight>[];
    var score = 100;

    final curve = _curve(caffeineLogs, halfLife, bedHour, now);
    final currentMg = curve.first.mgRemaining;
    final currentHourFloat = now.hour + now.minute / 60.0;
    var hoursToBed = bedHour - currentHourFloat;
    if (hoursToBed < 0) hoursToBed += 24;
    if (hoursToBed > 18) hoursToBed = 0;
    final parsedLogs = <MapEntry<int, double>>[];
    for (final log in caffeineLogs) {
      final dt = OmniData.entryTime(log);
      if (dt == null) continue;
      final mg = OmniData.caffeineMg(log);
      if (mg > 0) parsedLogs.add(MapEntry(dt.millisecondsSinceEpoch, mg));
    }
    double bedtimeTotal = 0;
    final targetMs = now.millisecondsSinceEpoch + (hoursToBed * 3600000).round();
    for (final entry in parsedLogs) {
      final elapsedH = (targetMs - entry.key) / 3600000.0;
      if (elapsedH >= 0 && elapsedH < 48) {
        bedtimeTotal += entry.value * math.pow(0.5, elapsedH / halfLife);
      }
    }
    final bedtimeMg = bedtimeTotal.round();

    // 1. Caffeine & brain/heart synergy
    if (bedtimeMg > 50) {
      final impact = bedtimeMg > 100 ? -15 : -10;
      score += impact;
      insights.add(SynergyInsight(
        id: 'caffeine_sleep_cascade',
        category: bedtimeMg > 100 ? 'critical' : 'warning',
        title: 'High Circulating Caffeine at Bedtime',
        description:
            'Projected ~${bedtimeMg}mg active caffeine at ${_two(bedHour)}:00 may delay slow-wave sleep.',
        primaryOrgan: 'brain',
        secondaryOrgan: 'heart',
        actionableStep: 'Hydrate and switch to non-caffeinated drinks to support clearance before bedtime.',
        scoreImpact: impact,
        params: {'mg': '$bedtimeMg', 'bedtime': '${_two(bedHour)}:00'},
      ));
    }

    // 2. Hydration vs kidney & brain (strictly today's logs)
    final waterTotal = waterLogs
        .where((e) => OmniData.entryDate(e) == today)
        .fold<double>(0, (sum, e) => sum + OmniData.waterMl(e));

    if (hasWaterToday && waterTotal < 1200) {
      score -= 8;
      insights.add(SynergyInsight(
        id: 'hydration_strain',
        category: 'warning',
        title: 'Low Daily Hydration Intake',
        description: "Today's logged intake (${waterTotal.round()}ml) is below the 1,200ml baseline threshold.",
        primaryOrgan: 'kidneys',
        secondaryOrgan: 'brain',
        actionableStep: 'Drink 500ml of water and keep electrolytes balanced.',
        scoreImpact: -8,
        params: {'water': '${waterTotal.round()}'},
      ));
    }

    // 3. Blood pressure & today's salt interaction
    final saltLoggedToday = saltLogs.any((item) {
      if (OmniData.entryDate(item) != today) return false;
      final isSalt = item['type'] == 'salt' || (item['sodium'] == true) || (item['sodium'] != null && item['type'] == null);
      final isHigh = item['level'] == 'high' || SynergyEngine._num(item['amount']) >= 2000 || SynergyEngine._num(item['saltMg']) >= 2000;
      return isSalt && isHigh;
    });

    if (hasBP) {
      final last = bpReadings.first;
      final sys = _num(last['systolic']).round();
      final dia = _num(last['diastolic']).round();
      final map = ((2 * dia + sys) / 3).round();
      if (sys >= 140 || dia >= 90) {
        score -= 18;
        insights.add(SynergyInsight(
          id: 'vascular_sodium_strain',
          category: 'critical',
          title: 'Elevated Blood Pressure Strain',
          description:
              'Latest reading $sys/$dia mmHg (MAP $map mmHg)${saltLoggedToday ? ' alongside high sodium logged today' : ''}.',
          primaryOrgan: 'heart',
          secondaryOrgan: 'kidneys',
          actionableStep:
              'Rest quietly for 5 minutes, re-measure BP, avoid excess sodium, and discuss persistent elevations with a clinician.',
          scoreImpact: -18,
          params: {'bp': '$sys/$dia', 'map': '$map'},
        ));
      } else if (sys >= 130 || dia >= 85 || (saltLoggedToday && map > 95)) {
        score -= 10;
        insights.add(SynergyInsight(
          id: 'vascular_sodium_strain',
          category: 'warning',
          title: 'Vascular & Sodium Load Notice',
          description:
              'Latest reading $sys/$dia mmHg (MAP $map mmHg)${saltLoggedToday ? ' with high sodium intake today' : ''}.',
          primaryOrgan: 'heart',
          secondaryOrgan: 'kidneys',
          actionableStep: 'Prioritize potassium-rich foods, hydration, and 5-10 minutes of slow paced breathing.',
          scoreImpact: -10,
          params: {'bp': '$sys/$dia', 'map': '$map'},
        ));
      }
    }

    // 4. Glucose & pancreas stability (no fake fallback)
    final double? glucoseVal = hasGlucose ? OmniData.glucoseMgDl(glucoseReadings.first) : null;
    if (glucoseVal != null && glucoseVal > 140) {
      score -= 12;
      final gLabel = '${glucoseVal.round()} mg/dL';
      insights.add(SynergyInsight(
        id: 'glucose_pancreas_spike',
        category: glucoseVal > 180 ? 'critical' : 'warning',
        title: 'Elevated Blood Glucose Reading',
        description: 'Latest reading at $gLabel indicates increased glycemic load.',
        primaryOrgan: 'pancreas',
        secondaryOrgan: 'liver',
        actionableStep: 'Consider a light 15-minute walk and hydrate with plain water.',
        scoreImpact: -12,
        params: {'glucose': gLabel},
      ));
    } else if (glucoseVal != null && glucoseVal < 70) {
      score -= 18;
      final gLabel = '${glucoseVal.round()} mg/dL';
      insights.add(SynergyInsight(
        id: 'glucose_low_alert',
        category: 'critical',
        title: 'Low Blood Glucose Alert',
        description: 'Latest reading at $gLabel is below 70 mg/dL.',
        primaryOrgan: 'pancreas',
        secondaryOrgan: 'brain',
        actionableStep: 'Check symptoms and follow standard fast-acting carbohydrate protocol if symptomatic.',
        scoreImpact: -18,
        params: {'glucose': gLabel},
      ));
    }

    // 5. Sleep recovery deficit
    final lastSleep = hasSleep ? sleepLogs.first : null;
    final lastSleepHours = lastSleep == null ? null : OmniData.sleepHours(lastSleep);
    if (lastSleep != null && lastSleepHours != null && lastSleepHours < 6) {
      score -= 10;
      insights.add(SynergyInsight(
        id: 'sleep_recovery_deficit',
        category: 'warning',
        title: 'Sleep Recovery Deficit',
        description:
            'Last logged sleep was ${lastSleepHours.toStringAsFixed(1)}h, below the 7-9h restorative baseline.',
        primaryOrgan: 'brain',
        secondaryOrgan: 'muscles',
        actionableStep: 'Reduce afternoon caffeine and aim for an earlier wind-down window tonight.',
        scoreImpact: -10,
        params: {'hours': lastSleepHours.toStringAsFixed(1)},
      ));
    }

    // 6. Drug / nutrient interaction detection
    final interactions = _detectInteractions(
      data['pills'] ?? const [],
      data['pillLogs'] ?? const [],
      caffeineLogs,
      foodLogs,
      today,
    );

    // 7. Personal correlations
    final correlations = _correlations(data);

    // 8. Complete 20-organ load map
    final bpLast = hasBP ? bpReadings.first : null;
    final String bpStatus;
    if (bpLast == null) {
      bpStatus = 'green';
    } else {
      final sys = _num(bpLast['systolic']);
      final dia = _num(bpLast['diastolic']);
      bpStatus = (sys >= 140 || dia >= 90)
          ? 'red'
          : (sys >= 130 || dia >= 85)
              ? 'yellow'
              : 'green';
    }
    final String gluStatus;
    if (glucoseVal == null) {
      gluStatus = 'green';
    } else if (glucoseVal < 70 || glucoseVal > 180) {
      gluStatus = 'red';
    } else if (glucoseVal > 140) {
      gluStatus = 'yellow';
    } else {
      gluStatus = 'green';
    }
    final String waterStatus = !hasWaterToday
        ? 'green'
        : waterTotal >= 2000
            ? 'green'
            : waterTotal >= 1200
                ? 'yellow'
                : 'red';
    final String brainStatus =
        (bedtimeMg > 100 || (lastSleepHours != null && lastSleepHours < 5.5))
            ? 'red'
            : (bedtimeMg > 50 || (lastSleepHours != null && lastSleepHours < 6.5))
                ? 'yellow'
                : 'green';

    OrganLoad makeOrgan(bool hasData, [String status = 'green', double strain = 15]) =>
        OrganLoad(hasData: hasData, status: status, strainPercent: hasData ? strain : 0);

    double strainFor(String status, double red, double yellow, double green) =>
        status == 'red' ? red : (status == 'yellow' ? yellow : green);

    final tinnitus = data['hearingTinnitus'] ?? const [];
    final skinWounds = data['skinWounds'] ?? const [];
    final bladderUTI = data['bladderUTI'] ?? const [];

    final organLoadMap = <String, OrganLoad>{
      'heart': makeOrgan(hasBP, bpStatus, strainFor(bpStatus, 85, 62, 22)),
      'pancreas': makeOrgan(hasGlucose, gluStatus, strainFor(gluStatus, 85, 60, 20)),
      'kidneys': makeOrgan(hasWaterToday, waterStatus, strainFor(waterStatus, 75, 50, 18)),
      'brain': makeOrgan(hasSleep || hasCaffeine, brainStatus, strainFor(brainStatus, 82, 58, 20)),
      'stomach': makeOrgan(foodLogs.isNotEmpty, 'green', 22),
      'muscles': makeOrgan(hasActivity, 'green', 20),
      'bones': makeOrgan((data['weight'] ?? const []).isNotEmpty, 'green', 18),
      'eyes': makeOrgan((data['vision'] ?? const []).isNotEmpty, 'green', 16),
      'ears': makeOrgan(
        (data['hearingTests'] ?? const []).isNotEmpty || tinnitus.isNotEmpty,
        tinnitus.isNotEmpty ? 'yellow' : 'green',
        tinnitus.isNotEmpty ? 45 : 15,
      ),
      'teeth': makeOrgan((data['dental'] ?? const []).isNotEmpty, 'green', 15),
      'skin': makeOrgan(
        (data['skinDaily'] ?? const []).isNotEmpty || skinWounds.isNotEmpty,
        skinWounds.isNotEmpty ? 'yellow' : 'green',
        skinWounds.isNotEmpty ? 48 : 15,
      ),
      'nails': makeOrgan((data['nails'] ?? const []).isNotEmpty, 'green', 15),
      'bladder': makeOrgan(
        (data['bladderUrination'] ?? const []).isNotEmpty || bladderUTI.isNotEmpty,
        bladderUTI.isNotEmpty ? 'yellow' : 'green',
        bladderUTI.isNotEmpty ? 55 : 15,
      ),
      'reproductive': makeOrgan((data['reproductiveCycles'] ?? const []).isNotEmpty, 'green', 15),
      'liver': makeOrgan((data['liver'] ?? const []).isNotEmpty, 'green', 18),
      'lungs': makeOrgan((data['lungs'] ?? const []).isNotEmpty, 'green', 16),
      'spleen': makeOrgan((data['spleen'] ?? const []).isNotEmpty, 'green', 15),
      'gallbladder': makeOrgan((data['gallbladder'] ?? const []).isNotEmpty, 'green', 15),
      'small_intestine': makeOrgan((data['smallIntestine'] ?? const []).isNotEmpty, 'green', 16),
      'large_intestine': makeOrgan((data['largeIntestine'] ?? const []).isNotEmpty, 'green', 16),
    };

    return SynergySnapshot(
      overallScore: hasAnyData ? score.clamp(25, 100) : null,
      dataCoverageCount: dataCoverageCount,
      dataCoverageTotal: coverageChecks.length,
      hasAnyData: hasAnyData,
      insights: insights,
      correlations: correlations,
      currentCaffeineMg: currentMg,
      bedtimeCaffeineMg: bedtimeMg,
      halfLifeHours: halfLife,
      bedtimeHour: bedHour,
      caffeineWarning: bedtimeMg > 50,
      decayCurve: curve,
      activeInteractions: interactions,
      organLoadMap: organLoadMap,
    );
  }
}

/// Replaces `{{name}}` placeholders in translation strings.
String formatTemplate(String template, [Map<String, String> params = const {}]) {
  var out = template;
  params.forEach((key, value) {
    out = out.replaceAll('{{$key}}', value);
  });
  return out;
}

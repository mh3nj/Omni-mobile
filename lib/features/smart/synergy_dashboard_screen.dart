import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/organ.dart';
import '../../core/services/intelligence_engine.dart';
import '../../core/services/synergy_engine.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

/// SynergyDashboard — organ cascade + cross-organ stress visualization.
///
/// Mirrors desktop `SynergyDashboard.tsx` using the pure Dart
/// `SynergyEngine` + `IntelligenceEngine` already in `core/services/`.
class SynergyDashboardScreen extends StatefulWidget {
  const SynergyDashboardScreen({super.key});

  @override
  State<SynergyDashboardScreen> createState() => _SynergyDashboardScreenState();
}

class _SynergyDashboardScreenState extends State<SynergyDashboardScreen> {
  SynergySnapshot? _synergy;
  List<LabDriftResult> _drifts = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();

    final caffeine = LocalStore.instance.getList('omni_caffeine');
    final water = LocalStore.instance.getList('omni_water');
    final bp = LocalStore.instance.getList('omni_bp');
    final glucose = LocalStore.instance.getList('omni_glucose');
    final sleep = LocalStore.instance.getList('omni_sleep');
    final pills = LocalStore.instance.getList('omni_pills');

    final synergy = SynergyEngine.compute(
      caffeineLogs: caffeine,
      waterLogs: water,
      bpLogs: bp,
      glucoseLogs: glucose,
      sleepLogs: sleep,
      pillLogs: pills,
    );

    // Lab drift from any glucose / BP readings we have
    final drifts = <LabDriftResult>[];
    if (glucose.isNotEmpty) {
      final readings = <MapEntry<DateTime, double>>[];
      for (final e in glucose) {
        final ts = DateTime.tryParse((e['timestamp'] ?? e['date'] ?? '').toString());
        if (ts == null) continue;
        final v = (e['value'] ?? 0) as num;
        readings.add(MapEntry(ts, v.toDouble()));
      }
      if (readings.isNotEmpty) {
        drifts.add(IntelligenceEngine.analyzeMarker(
          testName: 'Glucose',
          unit: 'mg/dL',
          readings: readings,
          normalMin: 70,
          normalMax: 140,
        ));
      }
    }
    if (bp.isNotEmpty) {
      final readings = <MapEntry<DateTime, double>>[];
      for (final e in bp) {
        final ts = DateTime.tryParse((e['timestamp'] ?? e['date'] ?? '').toString());
        if (ts == null) continue;
        final sys = (e['systolic'] ?? 0) as num;
        readings.add(MapEntry(ts, sys.toDouble()));
      }
      if (readings.isNotEmpty) {
        drifts.add(IntelligenceEngine.analyzeMarker(
          testName: 'Systolic BP',
          unit: 'mmHg',
          readings: readings,
          normalMin: 90,
          normalMax: 120,
        ));
      }
    }

    setState(() {
      _synergy = synergy;
      _drifts = drifts;
      _loaded = true;
    });
  }

  Color _statusColor(HealthStatus s) {
    switch (s) {
      case HealthStatus.good:
        return Colors.green;
      case HealthStatus.warn:
        return Colors.orange;
      case HealthStatus.bad:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(backgroundColor: c.bgPrimary, body: const Center(child: CircularProgressIndicator()));
    }

    final s = _synergy!;
    final score = s.overallScore ?? 0;
    final statusColor = score >= 80 ? Colors.green : score >= 60 ? Colors.orange : Colors.red;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('smart.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.t('smart.title').toUpperCase(),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.textTertiary),
            ),
            const SizedBox(height: 4),
            Text(context.t('smart.subtitle'), style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 22),

            // Overall score hero
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [statusColor.withValues(alpha: 0.15), statusColor.withValues(alpha: 0.05)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: statusColor.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.psychology_alt_outlined, color: statusColor, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        context.t('smart.overall_score'),
                        style: TextStyle(color: statusColor, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.6),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('$score', style: TextStyle(color: statusColor, fontSize: 56, fontWeight: FontWeight.w900, height: 1)),
                      const SizedBox(width: 8),
                      Text('/ 100', style: TextStyle(color: c.textTertiary, fontSize: 20)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    score >= 80 ? context.t('smart.excellent') : score >= 60 ? context.t('smart.good') : context.t('smart.poor'),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: score / 100,
                      minHeight: 7,
                      backgroundColor: statusColor.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation(statusColor),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Caffeine section
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.local_cafe_outlined, color: c.brand, size: 18),
                      const SizedBox(width: 10),
                      Text(
                        context.t('smart.caffeine'),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _StatChip(
                          label: context.t('smart.now'),
                          value: '${s.currentCaffeineMg} mg',
                          color: s.currentCaffeineMg > 100 ? Colors.red : Colors.green,
                        ),
                      ),
                      Expanded(
                        child: _StatChip(
                          label: context.t('smart.bedtime'),
                          value: '${s.bedtimeCaffeineMg} mg',
                          color: s.caffeineWarning ? Colors.red : Colors.green,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (s.caffeineWarning)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber, color: Colors.red, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.t('smart.caffeine_warning'),
                              style: TextStyle(color: Colors.red, fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(context.t('smart.decay_curve'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textSecondary)),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 120,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: s.decayCurve.length,
                      itemBuilder: (context, i) {
                        final point = s.decayCurve[i];
                        final isBedtime = point.isBedtime;
                        return Container(
                          width: 44,
                          margin: const EdgeInsets.only(right: 6),
                          child: Column(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: isBedtime ? Colors.red : c.bgTertiary,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: isBedtime ? Colors.red : c.border),
                                ),
                                child: Center(
                                  child: Text(
                                    '${point.mgRemaining}',
                                    style: TextStyle(
                                      color: isBedtime ? Colors.white : c.textMuted,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                point.clockLabel,
                                style: TextStyle(fontSize: 9, color: c.textMuted),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Active interactions
            if (s.activeInteractions.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.wifi_protected_setup, color: Colors.orange, size: 18),
                        const SizedBox(width: 10),
                        Text(
                          context.t('smart.interactions'),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...s.activeInteractions.map((i) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: Colors.orange, size: 14),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _interactionLabel(i),
                              style: TextStyle(fontSize: 13, color: c.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    )),
                  ],
                ),
              ),
              const SizedBox(height: 22),
            ],

            // Lab drift panel
            if (_drifts.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.science_outlined, color: c.brand, size: 18),
                        const SizedBox(width: 10),
                        Text(
                          context.t('smart.lab_drift'),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ..._drifts.map((d) => Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.bgTertiary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  d.testName,
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _statusColor(HealthStatus.values.firstWhere(
                                    (e) => _driftStatusToHealth(d.status) == e,
                                    orElse: () => HealthStatus.good,
                                  )).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _driftLabel(d.status),
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: _statusColor(HealthStatus.values.firstWhere(
                                      (e) => _driftStatusToHealth(d.status) == e,
                                      orElse: () => HealthStatus.good,
                                    )),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('${d.latestValue.toStringAsFixed(1)} ${d.unit}', style: TextStyle(fontSize: 14, color: c.textSecondary)),
                          if (d.projectedDaysToBoundary != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              context.t('smart.days_to_boundary').replaceAll('{{days}}', d.projectedDaysToBoundary.toString()),
                              style: TextStyle(fontSize: 12, color: c.textMuted),
                            ),
                          ],
                        ],
                      ),
                    )),
                  ],
                ),
              ),
              const SizedBox(height: 22),
            ],

            // Organ cascade (cross-organ stress)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.psychology, color: c.brand, size: 18),
                      const SizedBox(width: 10),
                      Text(
                        context.t('smart.organ_cascade'),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final organ in kOrgans.take(8))
                        _OrganPill(organ: organ, score: score),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }

  HealthStatus _driftStatusToHealth(String status) {
    switch (status) {
      case 'out_of_range':
        return HealthStatus.bad;
      case 'drifting_toward_high':
      case 'drifting_toward_low':
        return HealthStatus.warn;
      default:
        return HealthStatus.good;
    }
  }

  String _driftLabel(String status) {
    switch (status) {
      case 'out_of_range':
        return context.t('smart.out_of_range');
      case 'drifting_toward_high':
        return context.t('smart.drifting_high');
      case 'drifting_toward_low':
        return context.t('smart.drifting_low');
      case 'single_reading':
        return context.t('smart.single_reading');
      default:
        return context.t('smart.stable');
    }
  }

  String _interactionLabel(String id) {
    switch (id) {
      case 'iron_caffeine':
        return context.t('smart.interaction_iron_caffeine');
      case 'calcium_magnesium':
        return context.t('smart.interaction_calcium_magnesium');
      case 'thyroid_timing':
        return context.t('smart.interaction_thyroid_timing');
      default:
        return id;
    }
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _StatChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.bgTertiary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: c.textMuted)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }
}

class _OrganPill extends StatelessWidget {
  final Organ organ;
  final int score;
  const _OrganPill({required this.organ, required this.score});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isStressed = score < 60;
    return Container(
      width: 74,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: isStressed ? Colors.red.withValues(alpha: 0.1) : c.bgTertiary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isStressed ? Colors.red.withValues(alpha: 0.3) : c.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(organ.icon, size: 16, color: isStressed ? Colors.red : c.textSecondary),
          const SizedBox(height: 4),
          Text(
            organ.id.toUpperCase(),
            style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: isStressed ? Colors.red : c.textMuted),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

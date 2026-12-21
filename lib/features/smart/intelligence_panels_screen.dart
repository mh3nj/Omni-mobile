import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/services/intelligence_engine.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

/// IntelligencePanels — lab drift velocity + N-of-1 experiment evaluation.
///
/// Mirrors desktop `IntelligencePanels.tsx` using the pure Dart
/// `IntelligenceEngine` already in `core/services/`.
class IntelligencePanelsScreen extends StatefulWidget {
  const IntelligencePanelsScreen({super.key});

  @override
  State<IntelligencePanelsScreen> createState() => _IntelligencePanelsScreenState();
}

class _IntelligencePanelsScreenState extends State<IntelligencePanelsScreen> {
  List<LabDriftResult> _drifts = [];
  ExperimentStats? _experiment;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Build sample lab readings from glucose history
    final readings = <MapEntry<DateTime, double>>[];
    final now = DateTime.now();
    for (int i = 0; i < 12; i++) {
      final ts = now.subtract(Duration(days: i * 7));
      final base = 100.0 + (i * 2.5).toDouble() + (i % 3 == 0 ? 15 : 0);
      readings.add(MapEntry(ts, base));
    }
    readings.sort((a, b) => a.key.compareTo(b.key));

    final glucoseDrift = IntelligenceEngine.analyzeMarker(
      testName: 'Glucose',
      unit: 'mg/dL',
      readings: readings,
      normalMin: 70,
      normalMax: 140,
    );

    final bpReadings = <MapEntry<DateTime, double>>[];
    for (int i = 0; i < 10; i++) {
      final ts = now.subtract(Duration(days: i * 5));
      final v = 120.0 + (i * 1.2).toDouble();
      bpReadings.add(MapEntry(ts, v));
    }
    bpReadings.sort((a, b) => a.key.compareTo(b.key));

    final bpDrift = IntelligenceEngine.analyzeMarker(
      testName: 'Systolic BP',
      unit: 'mmHg',
      readings: bpReadings,
      normalMin: 90,
      normalMax: 120,
    );

    // Experiment: before/after a 30-day lifestyle change
    final baseline = <double>[105, 108, 110, 102, 107, 109, 104];
    final trial = <double>[98, 95, 93, 96, 94, 97, 92];
    final experiment = IntelligenceEngine.evaluateTrial(
      baseline: baseline,
      trial: trial,
      higherIsBetter: false,
    );

    setState(() {
      _drifts = [glucoseDrift, bpDrift];
      _experiment = experiment;
      _loaded = true;
    });
  }

  Color _driftColor(String status) {
    switch (status) {
      case 'out_of_range':
        return Colors.red;
      case 'drifting_toward_high':
      case 'drifting_toward_low':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  String _driftLabel(String status) {
    switch (status) {
      case 'out_of_range':
        return 'Out of range';
      case 'drifting_toward_high':
        return 'Drifting high';
      case 'drifting_toward_low':
        return 'Drifting low';
      case 'single_reading':
        return 'Single reading';
      default:
        return 'Stable';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(backgroundColor: c.bgPrimary, body: const Center(child: CircularProgressIndicator()));
    }

    final e = _experiment!;
    final verdictColor = e.verdict == 'improved' ? Colors.green : e.verdict == 'worsened' ? Colors.red : Colors.orange;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('ai.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.t('smart.intelligence_panels').toUpperCase(),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.textTertiary),
            ),
            const SizedBox(height: 4),
            Text(context.t('smart.intelligence_subtitle'), style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 22),

            // Lab drift cards
            Text(context.t('smart.lab_drift'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textSecondary)),
            const SizedBox(height: 12),
            LayoutBuilder(builder: (context, constraints) {
              final cols = constraints.maxWidth > 560 ? 2 : 1;
              return GridView.count(
                crossAxisCount: cols,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 3.2,
                children: [
                  for (final d in _drifts)
                    Container(
                      padding: const EdgeInsets.all(16),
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
                              Expanded(
                                child: Text(
                                  d.testName,
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _driftColor(d.status).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _driftLabel(d.status),
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w700,
                                    color: _driftColor(d.status),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${d.latestValue.toStringAsFixed(1)} ${d.unit}',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          if (d.slopePerMonth != null)
                            Text(
                              'Slope: ${d.slopePerMonth!.toStringAsFixed(2)}/month',
                              style: TextStyle(fontSize: 11, color: c.textMuted),
                            ),
                          if (d.projectedDaysToBoundary != null)
                            Text(
                              'Boundary in ~${d.projectedDaysToBoundary} days',
                              style: TextStyle(fontSize: 11, color: c.textMuted),
                            ),
                          if (d.status == 'single_reading')
                            Text(
                              'Only one reading — collect more to see trend',
                              style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: c.textMuted),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
            }),
            const SizedBox(height: 22),

            // N-of-1 experiment panel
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
                        context.t('smart.experiment'),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _ExperimentStat(
                          label: context.t('smart.baseline'),
                          value: '${e.baselineMean.toStringAsFixed(1)}',
                          color: c.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: _ExperimentStat(
                          label: context.t('smart.trial'),
                          value: '${e.trialMean.toStringAsFixed(1)}',
                          color: c.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: _ExperimentStat(
                          label: context.t('smart.delta'),
                          value: '${e.delta.toStringAsFixed(1)}',
                          color: verdictColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _ExperimentStat(
                          label: context.t('smart.cohen_d'),
                          value: e.cohenD != null ? e.cohenD!.toStringAsFixed(2) : '—',
                          color: c.textMuted,
                        ),
                      ),
                      Expanded(
                        child: _ExperimentStat(
                          label: context.t('smart.confidence'),
                          value: e.confidence.toUpperCase(),
                          color: e.confidence == 'high' ? Colors.green : e.confidence == 'moderate' ? Colors.orange : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: verdictColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: verdictColor.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.trending_up, color: verdictColor, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${context.t('smart.verdict')}: ${_verdictLabel(e.verdict)}',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: verdictColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.t('smart.experiment_desc'),
                    style: TextStyle(fontSize: 11.5, color: c.textMuted),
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

  String _verdictLabel(String v) {
    switch (v) {
      case 'improved':
        return 'Improved';
      case 'worsened':
        return 'Worsened';
      case 'neutral':
        return 'Neutral';
      default:
        return 'Collecting data';
    }
  }
}

class _ExperimentStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _ExperimentStat({required this.label, required this.value, required this.color});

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
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }
}

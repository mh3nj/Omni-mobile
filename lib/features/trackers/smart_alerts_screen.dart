import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

enum _Severity { critical, warning, info }

class _Alert {
  final _Severity severity;
  final String titleKey;
  final String suggestionKey;
  const _Alert(this.severity, this.titleKey, this.suggestionKey);
}

/// Reads the local stores that the Glucose, Water, Sleep, and Activity
/// trackers already write to and turns them into plain-language
/// alerts — this screen owns no data of its own, it's a lens onto
/// what's already tracked elsewhere.
class SmartAlertsScreen extends StatefulWidget {
  const SmartAlertsScreen({super.key});

  @override
  State<SmartAlertsScreen> createState() => _SmartAlertsScreenState();
}

class _SmartAlertsScreenState extends State<SmartAlertsScreen> {
  List<_Alert> _alerts = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _compute();
  }

  Future<void> _compute() async {
    await LocalStore.instance.init();
    final alerts = <_Alert>[];

    // Glucose
    final glucose = LocalStore.instance.getList('omni_glucose');
    if (glucose.isNotEmpty) {
      final sorted = [...glucose]..sort((a, b) => (b['time'] as String).compareTo(a['time'] as String));
      final last = (sorted.first['value'] as num).toDouble();
      if (last >= 140) {
        alerts.add(const _Alert(_Severity.critical, 'alerts.high_glucose', 'alerts.high_glucose_suggestion'));
      } else if (last < 70) {
        alerts.add(const _Alert(_Severity.critical, 'alerts.low_glucose', 'alerts.low_glucose_suggestion'));
      }
    }

    // Water — today's total
    final water = LocalStore.instance.getList('omni_water');
    final now = DateTime.now();
    final todayMl = water.where((e) {
      final t = DateTime.parse(e['time'] as String);
      return t.year == now.year && t.month == now.month && t.day == now.day;
    }).fold(0, (sum, e) => sum + (e['amountMl'] as num).toInt());
    if (todayMl < 1000) {
      alerts.add(const _Alert(_Severity.warning, 'alerts.low_water', 'alerts.low_water_suggestion'));
    }

    // Sleep — most recent night
    final sleep = LocalStore.instance.getList('omni_sleep');
    if (sleep.isNotEmpty) {
      final sorted = [...sleep]..sort((a, b) => (b['bedtime'] as String).compareTo(a['bedtime'] as String));
      final bed = DateTime.parse(sorted.first['bedtime'] as String);
      final wake = DateTime.parse(sorted.first['waketime'] as String);
      final hours = wake.difference(bed).inMinutes / 60.0;
      if (hours < 6) {
        alerts.add(const _Alert(_Severity.warning, 'alerts.poor_sleep', 'alerts.poor_sleep_suggestion'));
      }
    }

    // Activity — nothing in the last 2 days
    final activity = LocalStore.instance.getList('omni_activity');
    final hasRecentActivity = activity.any((e) {
      final t = DateTime.parse(e['time'] as String);
      return now.difference(t).inHours < 48;
    });
    if (!hasRecentActivity) {
      alerts.add(const _Alert(_Severity.info, 'alerts.no_activity', 'alerts.no_activity_suggestion'));
    }

    setState(() {
      _alerts = alerts;
      _loaded = true;
    });
  }

  Color _severityColor(_Severity s, OmniColors c) {
    switch (s) {
      case _Severity.critical:
        return c.statusBad;
      case _Severity.warning:
        return c.statusWarn;
      case _Severity.info:
        return c.textTertiary;
    }
  }

  IconData _severityIcon(_Severity s) {
    switch (s) {
      case _Severity.critical:
        return Icons.error_outline;
      case _Severity.warning:
        return Icons.warning_amber_outlined;
      case _Severity.info:
        return Icons.info_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('alerts.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final criticalCount = _alerts.where((a) => a.severity == _Severity.critical).length;
    final warningCount = _alerts.where((a) => a.severity == _Severity.warning).length;
    final infoCount = _alerts.where((a) => a.severity == _Severity.info).length;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(
        title: Text(context.t('alerts.title')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => _loaded = false);
              _compute();
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: _CountCard(count: criticalCount, label: context.t('alerts.critical_count'), color: c.statusBad)),
                const SizedBox(width: 10),
                Expanded(child: _CountCard(count: warningCount, label: context.t('alerts.warnings_count'), color: c.statusWarn)),
                const SizedBox(width: 10),
                Expanded(child: _CountCard(count: infoCount, label: context.t('alerts.info_count'), color: c.textTertiary)),
              ],
            ),
            const SizedBox(height: 20),
            if (_alerts.isEmpty)
              OmniCard(
                child: Row(
                  children: [
                    Icon(Icons.check_circle, color: c.statusGood, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.t('alerts.all_clear'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                          Text(context.t('alerts.all_clear_text'), style: TextStyle(fontSize: 12.5, color: c.textTertiary)),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final a in _alerts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OmniCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(_severityIcon(a.severity), color: _severityColor(a.severity, c), size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.t(a.titleKey), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                              const SizedBox(height: 2),
                              Text(context.t(a.suggestionKey), style: TextStyle(fontSize: 12.5, color: c.textTertiary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  final int count;
  final String label;
  final Color color;
  const _CountCard({required this.count, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$count', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: TextStyle(fontSize: 10.5, color: c.textTertiary), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

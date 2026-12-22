import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

enum _Severity { critical, warning, info }

class _Alert {
  final String id;
  final _Severity severity;
  final String titleKey;
  final String messageKey;
  final Map<String, String>? messageArgs;
  final String suggestionKey;
  bool dismissed;
  final String createdAt;
  _Alert({
    required this.id,
    required this.severity,
    required this.titleKey,
    required this.messageKey,
    this.messageArgs,
    required this.suggestionKey,
    required this.dismissed,
    required this.createdAt,
  });
}

const _kDismissedKey = 'omni_alerts_dismissed';

class SmartAlertsScreen extends StatefulWidget {
  const SmartAlertsScreen({super.key});

  @override
  State<SmartAlertsScreen> createState() => _SmartAlertsScreenState();
}

class _SmartAlertsScreenState extends State<SmartAlertsScreen> {
  List<_Alert> _alerts = [];
  bool _loaded = false;
  DateTime? _lastCheck;
  Timer? _timer;
  Set<String> _dismissed = {};

  @override
  void initState() {
    super.initState();
    _load();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getString(_kDismissedKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _dismissed = raw.split(',').toSet();
      } catch (_) {}
    }
    await _compute();
    if (mounted) setState(() => _loaded = true);
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(hours: 1), (_) {
      if (mounted) _compute();
    });
  }

  Future<void> _compute() async {
    await LocalStore.instance.init();
    final now = DateTime.now();
    final alerts = <_Alert>[];
    final c = context.colors;

    try {
      // ── Glucose ──
      final glucose = LocalStore.instance.getList('omni_glucose');
      if (glucose.isNotEmpty) {
        final sorted = [...glucose]..sort((a, b) {
          final ta = (a['timestamp'] ?? a['time'] ?? '') as String;
          final tb = (b['timestamp'] ?? b['time'] ?? '') as String;
          return tb.compareTo(ta);
        });
        final last = sorted.first;
        final val = (last['value'] ?? last['amount'] ?? 0) as num?;
        if (val != null) {
          final dv = val.toDouble();
          if (dv > 180) {
            alerts.add(_Alert(
              id: 'glucose-high-${last['id'] ?? last['date'] ?? now.toIso8601String()}',
              severity: _Severity.critical,
              titleKey: 'alerts.high_glucose',
              messageKey: 'alerts.high_glucose_msg',
              messageArgs: {'value': dv.toInt().toString()},
              suggestionKey: 'alerts.high_glucose_suggestion',
              dismissed: _dismissed.contains('glucose-high'),
              createdAt: (last['updatedAt'] ?? last['timestamp'] ?? last['date'] ?? now.toIso8601String()).toString(),
            ));
          } else if (dv < 70) {
            alerts.add(_Alert(
              id: 'glucose-low-${last['id'] ?? last['date'] ?? now.toIso8601String()}',
              severity: _Severity.critical,
              titleKey: 'alerts.low_glucose',
              messageKey: 'alerts.low_glucose_msg',
              messageArgs: {'value': dv.toInt().toString()},
              suggestionKey: 'alerts.low_glucose_suggestion',
              dismissed: _dismissed.contains('glucose-low'),
              createdAt: (last['updatedAt'] ?? last['timestamp'] ?? last['date'] ?? now.toIso8601String()).toString(),
            ));
          }
        }
      }
    } catch (_) {}

    try {
      // ── Blood Pressure ──
      final bp = LocalStore.instance.getList('omni_bp');
      if (bp.isNotEmpty) {
        final sorted = [...bp]..sort((a, b) {
          final ta = (a['timestamp'] ?? a['time'] ?? '') as String;
          final tb = (b['timestamp'] ?? b['time'] ?? '') as String;
          return tb.compareTo(ta);
        });
        final last = sorted.first;
        final sys = (last['systolic'] as num?)?.toInt() ?? 0;
        final dia = (last['diastolic'] as num?)?.toInt() ?? 0;
        if (sys > 0 && (sys >= 140 || dia >= 90)) {
          alerts.add(_Alert(
            id: 'bp-high-${last['id'] ?? last['date'] ?? now.toIso8601String()}',
            severity: _Severity.warning,
            titleKey: 'alerts.high_bp',
            messageKey: 'alerts.high_bp_msg',
            messageArgs: {'systolic': sys.toString(), 'diastolic': dia.toString()},
            suggestionKey: 'alerts.high_bp_suggestion',
            dismissed: _dismissed.contains('bp-high'),
            createdAt: (last['updatedAt'] ?? last['timestamp'] ?? last['date'] ?? now.toIso8601String()).toString(),
          ));
        }
      }
    } catch (_) {}

    try {
      // ── Water ──
      final water = LocalStore.instance.getList('omni_water');
      final today = DateTime.now();
      int todayMl = 0;
      for (final e in water) {
        try {
          final t = DateTime.tryParse((e['date'] ?? e['time'] ?? e['timestamp'] ?? '') as String);
          if (t != null && t.year == today.year && t.month == today.month && t.day == today.day) {
            todayMl += ((e['amount'] ?? e['amountMl'] ?? 0) as num? ?? 0).toInt();
          }
        } catch (_) {}
      }
      if (todayMl > 0 && todayMl < 1000) {
        alerts.add(_Alert(
          id: 'water-low-${today.toIso8601String().split('T')[0]}',
          severity: _Severity.warning,
          titleKey: 'alerts.low_water',
          messageKey: 'alerts.low_water_msg',
          messageArgs: {'value': todayMl.toString()},
          suggestionKey: 'alerts.low_water_suggestion',
          dismissed: _dismissed.contains('water-low'),
          createdAt: today.toIso8601String(),
        ));
      }
    } catch (_) {}

    try {
      // ── Sleep ──
      final sleep = LocalStore.instance.getList('omni_sleep');
      if (sleep.isNotEmpty) {
        final sorted = [...sleep]..sort((a, b) {
          final ta = (a['bedtime'] ?? a['timestamp'] ?? '') as String;
          final tb = (b['bedtime'] ?? b['timestamp'] ?? '') as String;
          return tb.compareTo(ta);
        });
        final last = sorted.first;
        final bedRaw = (last['bedtime'] ?? '') as String;
        final wakeRaw = (last['waketime'] ?? last['wakeTime'] ?? '') as String;
        double? hours;
        try {
          if (bedRaw.isNotEmpty && wakeRaw.isNotEmpty) {
            DateTime bed, wake;
            // Try HH:mm first (web format), then full ISO
            final bedParts = bedRaw.split(':');
            final wakeParts = wakeRaw.split(':');
            if (bedParts.length >= 2 && wakeParts.length >= 2) {
              final now = DateTime.now();
              bed = DateTime(now.year, now.month, now.day, int.parse(bedParts[0]), int.parse(bedParts[1]));
              wake = DateTime(now.year, now.month, now.day, int.parse(wakeParts[0]), int.parse(wakeParts[1]));
              if (wake.isBefore(bed)) wake = wake.add(const Duration(days: 1));
            } else {
              bed = DateTime.parse(bedRaw);
              wake = DateTime.parse(wakeRaw);
            }
            hours = wake.difference(bed).inMinutes / 60.0;
          }
        } catch (_) {}
        if (hours != null && hours < 6) {
          alerts.add(_Alert(
            id: 'sleep-poor-${last['id'] ?? last['date'] ?? now.toIso8601String()}',
            severity: _Severity.warning,
            titleKey: 'alerts.poor_sleep',
            messageKey: 'alerts.poor_sleep_msg',
            messageArgs: {'value': hours.toStringAsFixed(1)},
            suggestionKey: 'alerts.poor_sleep_suggestion',
            dismissed: _dismissed.contains('sleep-poor'),
            createdAt: (last['updatedAt'] ?? last['timestamp'] ?? last['date'] ?? now.toIso8601String()).toString(),
          ));
        }
      }
    } catch (_) {}

    try {
      // ── Activity ──
      final activity = LocalStore.instance.getList('omni_activity');
      final weekAgo = now.subtract(const Duration(days: 7));
      bool hasRecent = false;
      for (final e in activity) {
        try {
          final t = DateTime.tryParse((e['date'] ?? e['time'] ?? e['timestamp'] ?? '') as String);
          if (t != null && t.isAfter(weekAgo)) {
            hasRecent = true;
            break;
          }
        } catch (_) {}
      }
      if (!hasRecent && activity.isNotEmpty) {
        alerts.add(_Alert(
          id: 'no-activity-${now.toIso8601String().split('T')[0]}',
          severity: _Severity.warning,
          titleKey: 'alerts.no_activity',
          messageKey: 'alerts.no_activity_msg',
          suggestionKey: 'alerts.no_activity_suggestion',
          dismissed: _dismissed.contains('no-activity'),
          createdAt: now.toIso8601String(),
        ));
      }
    } catch (_) {}

    alerts.sort((a, b) {
      final sa = a.severity.index;
      final sb = b.severity.index;
      if (sa != sb) return sb.compareTo(sa);
      return b.createdAt.compareTo(a.createdAt);
    });

    final active = alerts.where((a) => !a.dismissed).toList();

    if (mounted) {
      setState(() {
        _alerts = alerts;
        _lastCheck = now;
      });
    }
  }

  Future<void> _dismiss(String id) async {
    setState(() {
      _alerts = _alerts.map((a) => a.id == id ? _Alert(
        id: a.id, severity: a.severity, titleKey: a.titleKey, messageKey: a.messageKey,
        messageArgs: a.messageArgs, suggestionKey: a.suggestionKey, dismissed: true, createdAt: a.createdAt,
      ) : a).toList();
      _dismissed.add(id);
    });
    await LocalStore.instance.setString(_kDismissedKey, _dismissed.join(','));
  }

  Future<void> _dismissAll() async {
    setState(() {
      _alerts = _alerts.map((a) => _Alert(
        id: a.id, severity: a.severity, titleKey: a.titleKey, messageKey: a.messageKey,
        messageArgs: a.messageArgs, suggestionKey: a.suggestionKey, dismissed: true, createdAt: a.createdAt,
      )).toList();
      _dismissed = _alerts.map((a) => a.id).toSet();
    });
    await LocalStore.instance.setString(_kDismissedKey, _dismissed.join(','));
  }

  Color _severityColor(_Severity s, OmniColors c) {
    switch (s) {
      case _Severity.critical: return c.statusBad;
      case _Severity.warning: return c.statusWarn;
      case _Severity.info: return c.textTertiary;
    }
  }

  IconData _severityIcon(_Severity s) {
    switch (s) {
      case _Severity.critical: return Icons.error_outline;
      case _Severity.warning: return Icons.warning_amber_outlined;
      case _Severity.info: return Icons.info_outline;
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
    final active = _alerts.where((a) => !a.dismissed).toList();
    final criticalCount = active.where((a) => a.severity == _Severity.critical).length;
    final warningCount = active.where((a) => a.severity == _Severity.warning).length;
    final infoCount = active.where((a) => a.severity == _Severity.info).length;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(
        title: Text(context.t('alerts.title')),
        actions: [
          if (active.isNotEmpty)
            TextButton(onPressed: _dismissAll, child: Text(context.t('alerts.dismiss_all'), style: const TextStyle(fontSize: 13))),
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => _compute()),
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
            if (_lastCheck != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Icon(Icons.access_time, size: 16, color: c.textMuted),
                    const SizedBox(width: 6),
                    Text('${context.t('alerts.updated')}: ${_lastCheck!.toLocal().toString().substring(11, 16)}',
                        style: TextStyle(fontSize: 11, color: c.textMuted)),
                  ],
                ),
              ),
            if (active.isEmpty)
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
              for (final a in active)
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
                              Text(
                                context.t(a.messageKey, a.messageArgs),
                                style: TextStyle(fontSize: 12.5, color: c.textTertiary),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(Icons.lightbulb_outline, size: 14, color: c.textMuted),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(context.t(a.suggestionKey), style: TextStyle(fontSize: 11.5, color: c.textSecondary)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          color: c.textMuted,
                          onPressed: () => _dismiss(a.id),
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

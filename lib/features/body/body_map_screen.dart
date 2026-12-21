import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/organ.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'widgets/body_map.dart';

class BodyMapScreen extends StatelessWidget {
  final void Function(String organId) onOpenOrgan;
  const BodyMapScreen({super.key, required this.onOpenOrgan});

  HealthStatus _glucoseStatus(double v) {
    if (v < 70 || v >= 140) return HealthStatus.bad;
    if (v < 100) return HealthStatus.good;
    return HealthStatus.warn;
  }

  /// Computes the same statuses the web app derives in App.tsx:
  /// pancreas from the last glucose reading, heart from the last BP
  /// reading, kidneys from today's total water. Everything else
  /// defaults to green until a tracker records data.
  Map<String, OrganStatusInfo> _liveStatuses() {
    final statuses = <String, OrganStatusInfo>{};

    final glucose = LocalStore.instance.getList('omni_glucose');
    if (glucose.isNotEmpty) {
      final value = (glucose.first['value'] as num).toDouble();
      statuses['pancreas'] = OrganStatusInfo(
        status: _glucoseStatus(value),
        lastValue: '${value.toStringAsFixed(0)} mg/dL',
      );
    }

    final bp = LocalStore.instance.getList('omni_bp');
    if (bp.isNotEmpty) {
      final sys = (bp.first['systolic'] as num).toInt();
      final dia = (bp.first['diastolic'] as num).toInt();
      final HealthStatus status;
      if (sys >= 140 || dia >= 90) {
        status = HealthStatus.bad;
      } else if (sys >= 130 || dia >= 80) {
        status = HealthStatus.warn;
      } else {
        status = HealthStatus.good;
      }
      statuses['heart'] = OrganStatusInfo(status: status, lastValue: '$sys/$dia');
    }

    final water = LocalStore.instance.getList('omni_water');
    if (water.isNotEmpty) {
      final now = DateTime.now();
      final todayTotal = water
          .where((e) {
            final t = DateTime.tryParse((e['time'] as String?) ?? '');
            if (t == null) return false;
            return t.year == now.year && t.month == now.month && t.day == now.day;
          })
          .fold<int>(0, (sum, e) => sum + ((e['amountMl'] as num?) ?? 0).toInt());
      final status = todayTotal >= 2000
          ? HealthStatus.good
          : todayTotal >= 1000
              ? HealthStatus.warn
              : HealthStatus.bad;
      statuses['kidneys'] = OrganStatusInfo(status: status, lastValue: '$todayTotal ml');
    }

    return statuses;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          context.t('nav.body').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.textTertiary),
        ),
        const SizedBox(height: 4),
        Text(
          context.t('body.title'),
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          context.t('body.subtitle'),
          style: TextStyle(color: c.textTertiary, fontSize: 13),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        BodyMap(
          organs: kOrgans,
          statuses: _liveStatuses(),
          onNavigate: onOpenOrgan,
        ),
      ],
    );
  }
}

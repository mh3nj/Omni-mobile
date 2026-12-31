import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/organ.dart';
import '../../core/services/synergy_engine.dart';
import '../../core/storage/omni_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'widgets/body_map.dart';

class BodyMapScreen extends StatefulWidget {
  final void Function(String organId) onOpenOrgan;
  const BodyMapScreen({super.key, required this.onOpenOrgan});

  @override
  State<BodyMapScreen> createState() => _BodyMapScreenState();
}

class _BodyMapScreenState extends State<BodyMapScreen> {
  HealthStatus _mapStatus(String status) {
    if (status == 'red') return HealthStatus.bad;
    if (status == 'yellow') return HealthStatus.warn;
    return HealthStatus.good;
  }

  int _entryCount(String organId, Map<String, List<Map<String, dynamic>>> data) {
    List<String> keys;
    switch (organId) {
      case 'stomach':
        keys = ['food'];
        break;
      case 'eyes':
        keys = ['vision'];
        break;
      case 'ears':
        keys = ['hearingTests', 'hearingTinnitus'];
        break;
      case 'teeth':
        keys = ['dental'];
        break;
      case 'skin':
        keys = ['skinDaily', 'skinWounds'];
        break;
      case 'nails':
        keys = ['nails'];
        break;
      case 'bladder':
        keys = ['bladderUrination', 'bladderUTI'];
        break;
      case 'reproductive':
        keys = ['reproductiveCycles'];
        break;
      case 'liver':
        keys = ['liver'];
        break;
      case 'lungs':
        keys = ['lungs'];
        break;
      case 'spleen':
        keys = ['spleen'];
        break;
      case 'gallbladder':
        keys = ['gallbladder'];
        break;
      case 'small_intestine':
        keys = ['smallIntestine'];
        break;
      case 'large_intestine':
        keys = ['largeIntestine'];
        break;
      default:
        keys = const [];
    }
    var total = 0;
    for (final k in keys) {
      total += (data[k] ?? const []).length;
    }
    return total;
  }

  Map<String, OrganStatusInfo> _liveStatuses() {
    final data = OmniData.loadSynergyInput();
    final snap = SynergyEngine.compute(data: data);
    final statuses = <String, OrganStatusInfo>{};

    final water = data['water'] ?? const [];
    final waterToday =
        water.where((e) => OmniData.isToday(e)).fold<int>(0, (sum, e) => sum + OmniData.waterMl(e).round());
    final bp = OmniData.sortedNewest(data['bp'] ?? const []);
    final glucose = OmniData.sortedNewest(data['glucose'] ?? const []);
    final sleep = OmniData.sortedNewest(data['sleep'] ?? const []);
    final weight = OmniData.sortedNewest(data['weight'] ?? const []);
    final activity = data['activity'] ?? const [];
    final activityMin = activity.fold<int>(0, (sum, e) => sum + OmniData.activityMin(e).round());
    final caffeine = data['caffeine'] ?? const [];

    String? lastValueFor(String organId) {
      switch (organId) {
        case 'pancreas':
          if (glucose.isEmpty) return null;
          final v = OmniData.glucoseMgDl(glucose.first);
          return v > 0 ? '${v.round()} mg/dL' : null;
        case 'heart':
          if (bp.isEmpty) return null;
          final sys = (bp.first['systolic'] as num?)?.toInt() ?? 0;
          final dia = (bp.first['diastolic'] as num?)?.toInt() ?? 0;
          return sys > 0 ? '$sys/$dia mmHg' : null;
        case 'kidneys':
          return water.isNotEmpty ? '$waterToday ml' : null;
        case 'brain':
          final h = sleep.isEmpty ? null : OmniData.sleepHours(sleep.first);
          if (h != null) return '${h.toStringAsFixed(1)} h';
          if (caffeine.isNotEmpty) return '${snap.bedtimeCaffeineMg} mg @ bed';
          return null;
        case 'muscles':
          return activity.isNotEmpty ? '$activityMin min' : null;
        case 'bones':
          if (weight.isEmpty) return null;
          return '${OmniData.weightKg(weight.first).toStringAsFixed(1)} kg';
        default:
          final count = _entryCount(organId, data);
          return count > 0 ? '$count' : null;
      }
    }

    snap.organLoadMap.forEach((organId, load) {
      if (!load.hasData) return;
      statuses[organId] = OrganStatusInfo(
        status: _mapStatus(load.status),
        lastValue: lastValueFor(organId),
      );
    });

    return statuses;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final statuses = _liveStatuses();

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
        const SizedBox(height: 16),
        BodyMap(
          organs: kOrgans,
          statuses: statuses,
          onNavigate: (id) {
            widget.onOpenOrgan(id);
          },
        ),
        const SizedBox(height: 14),
        _buildCascadesPanel(context, statuses),
      ],
    );
  }

  Widget _buildCascadesPanel(BuildContext context, Map<String, OrganStatusInfo> statuses) {
    final c = context.colors;
    final activeCount = statuses.values.where((s) => s.status != HealthStatus.good).length;
    final trackedCount = statuses.length;
    return OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.share, size: 16, color: c.brand),
              const SizedBox(width: 8),
              Expanded(child: Text(context.t('body.cascades_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: c.statusWarn.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.warning_amber, size: 12, color: c.statusWarn),
                    const SizedBox(width: 4),
                    Text('$activeCount', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c.statusWarn)),
                    Text(' ${context.t('body.cascade_signals')}', style: TextStyle(fontSize: 10, color: c.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('body.tracked_systems'), style: TextStyle(fontSize: 10.5, color: c.textSecondary)),
                    Text('$trackedCount', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('body.cross_organ_links'), style: TextStyle(fontSize: 10.5, color: c.textSecondary)),
                    Text('${trackedCount - 1}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: statuses.entries.map((e) {
              final status = e.value;
              final color = status.status == HealthStatus.bad ? c.statusBad : status.status == HealthStatus.warn ? c.statusWarn : c.statusGood;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(8), border: Border.all(color: color.withValues(alpha: 0.3))),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(context.t('organs.${e.key}'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c.textPrimary)),
                    if ((status.lastValue ?? '').isNotEmpty)
                      Text(' · ${status.lastValue}', style: TextStyle(fontSize: 10, color: c.textTertiary)),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/organ.dart';
import '../../core/services/synergy_engine.dart';
import '../../core/storage/omni_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'widgets/body_map.dart';
import 'widgets/glb_model_viewer.dart';

class BodyMapScreen extends StatefulWidget {
  final void Function(String organId) onOpenOrgan;
  const BodyMapScreen({super.key, required this.onOpenOrgan});

  @override
  State<BodyMapScreen> createState() => _BodyMapScreenState();
}

class _BodyMapScreenState extends State<BodyMapScreen> {
  bool _view3D = false;
  bool _isFemale = false;
  bool _autoRotate = true;
  String _selectedOrgan = 'heart';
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
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _viewChip(context, true, context.t('body.view_3d')),
              _viewChip(context, false, context.t('body.view_atlas')),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_view3D)
          _build3DView(context, statuses)
        else
          BodyMap(
            organs: kOrgans,
            statuses: statuses,
            onNavigate: (id) {
              widget.onOpenOrgan(id);
            },
          ),
      ],
    );
  }

  Widget _viewChip(BuildContext context, bool value, String label) {
    final c = context.colors;
    final active = _view3D == value;
    return GestureDetector(
      onTap: () => setState(() => _view3D = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(color: active ? c.brand : Colors.transparent, borderRadius: BorderRadius.circular(8)),
        child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? c.brandInk : c.textSecondary)),
      ),
    );
  }

  Widget _build3DView(BuildContext context, Map<String, OrganStatusInfo> statuses) {
    final c = context.colors;
    final status = statuses[_selectedOrgan];
    final statusColor = status == null
        ? c.textMuted
        : status.status == HealthStatus.bad
            ? c.statusBad
            : status.status == HealthStatus.warn
                ? c.statusWarn
                : c.statusGood;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ChoiceChip(
              avatar: const Icon(Icons.male_rounded, size: 16),
              label: Text(context.t('anatomy.sex_male')),
              selected: !_isFemale,
              onSelected: (_) => setState(() => _isFemale = false),
              selectedColor: c.brand,
              labelStyle: TextStyle(color: !_isFemale ? c.brandInk : c.textSecondary),
              backgroundColor: c.bgTertiary,
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              avatar: const Icon(Icons.female_rounded, size: 16),
              label: Text(context.t('anatomy.sex_female')),
              selected: _isFemale,
              onSelected: (_) => setState(() => _isFemale = true),
              selectedColor: c.brand,
              labelStyle: TextStyle(color: _isFemale ? c.brandInk : c.textSecondary),
              backgroundColor: c.bgTertiary,
            ),
          ],
        ),
        const SizedBox(height: 12),
        GlbModelViewer(
          organId: _selectedOrgan,
          isFemale: _isFemale,
          autoRotate: _autoRotate,
          height: 360,
        ),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('body.selected_organ'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textTertiary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final o in kOrgans)
                    ChoiceChip(
                      avatar: Icon(
                        o.icon,
                        size: 15,
                        color: statuses[o.id] == null
                            ? c.textMuted
                            : statuses[o.id]!.status == HealthStatus.bad
                                ? c.statusBad
                                : statuses[o.id]!.status == HealthStatus.warn
                                    ? c.statusWarn
                                    : c.statusGood,
                      ),
                      label: Text(context.t('organs.${o.id}'), style: const TextStyle(fontSize: 11)),
                      selected: _selectedOrgan == o.id,
                      onSelected: (_) => setState(() => _selectedOrgan = o.id),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _selectedOrgan == o.id ? c.brandInk : c.textSecondary),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${context.t('organs.${_selectedOrgan}')}: ${status?.lastValue ?? context.t('status.no_data')}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textPrimary),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => widget.onOpenOrgan(_selectedOrgan),
                    child: Text(context.t('body.open_tracker')),
                  ),
                ],
              ),
            ],
          ),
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
              final color = status == null ? c.textMuted : status.status == HealthStatus.bad ? c.statusBad : status.status == HealthStatus.warn ? c.statusWarn : c.statusGood;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(8), border: Border.all(color: color.withValues(alpha: 0.3))),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(context.t('organs.${e.key}'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c.textPrimary)),
                    if (status?.lastValue != null && status!.lastValue!.isNotEmpty)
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

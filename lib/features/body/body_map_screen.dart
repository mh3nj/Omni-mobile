import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/models/organ.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'widgets/body_map.dart';
import 'widgets/glb_model_viewer.dart';

enum _ViewMode { atlas2d, model3d }

class BodyMapScreen extends StatefulWidget {
  final void Function(String organId) onOpenOrgan;
  const BodyMapScreen({super.key, required this.onOpenOrgan});

  @override
  State<BodyMapScreen> createState() => _BodyMapScreenState();
}

class _BodyMapScreenState extends State<BodyMapScreen> {
  _ViewMode _viewMode = _ViewMode.atlas2d;
  String _focusedOrganId = 'heart';

  HealthStatus _glucoseStatus(double v) {
    if (v < 70 || v >= 140) return HealthStatus.bad;
    if (v < 100) return HealthStatus.good;
    return HealthStatus.warn;
  }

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
    final statuses = _liveStatuses();
    final focusedStatus = statuses[_focusedOrganId];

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

        // 2D Atlas / 3D Model view toggle
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: () => setState(() => _viewMode = _ViewMode.atlas2d),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _viewMode == _ViewMode.atlas2d ? c.accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    context.t('anatomy.mode_atlas'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _viewMode == _ViewMode.atlas2d ? c.accentText : c.textSecondary,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _viewMode = _ViewMode.model3d),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _viewMode == _ViewMode.model3d ? c.accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    context.t('anatomy.mode_3d'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _viewMode == _ViewMode.model3d ? c.accentText : c.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        if (_viewMode == _ViewMode.model3d) ...[
          Expanded(
            child: GlbModelViewer(
              organId: _focusedOrganId,
              autoRotate: true,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.t('organs.${_focusedOrganId}'),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.textPrimary),
            textAlign: TextAlign.center,
          ),
          ElevatedButton.icon(
            onPressed: () => widget.onOpenOrgan(_focusedOrganId),
            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
            label: Text(
              context.t('anatomy.open_tracker'),
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: c.accentText,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 16),
        ] else ...[
          BodyMap(
            organs: kOrgans,
            statuses: statuses,
            onNavigate: (id) {
              setState(() => _focusedOrganId = id);
              widget.onOpenOrgan(id);
            },
          ),
        ],
      ],
    );
  }
}

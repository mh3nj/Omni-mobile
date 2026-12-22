import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/services/data_portability.dart';
import '../../core/services/synergy_engine.dart';
import '../../core/storage/omni_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'intelligence_panels_screen.dart';

/// Cross-organ synergy dashboard, ported 1:1 from the web/desktop
/// `SynergyDashboard.tsx`: honest score + coverage banner, caffeine
/// pharmacokinetics with decay chart, drug/nutrient interaction checks,
/// cascade insights with organ chips, personal correlations, and the
/// three intelligence tabs (Root-Cause Replay, N-of-1 Experiments,
/// Lab Drift & Doctor Brief). Rendered inline inside the app shell.
class SynergyDashboardScreen extends StatefulWidget {
  final VoidCallback? onOpenQuickLog;
  final ValueChanged<String>? onNavigateOrgan;

  const SynergyDashboardScreen({super.key, this.onOpenQuickLog, this.onNavigateOrgan});

  @override
  State<SynergyDashboardScreen> createState() => _SynergyDashboardScreenState();
}

class _SynergyDashboardScreenState extends State<SynergyDashboardScreen> {
  SynergySnapshot? _snapshot;
  String _tab = 'matrix';
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final data = OmniData.loadSynergyInput();
    final snap = SynergyEngine.compute(data: data);
    if (mounted) setState(() => _snapshot = snap);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final snap = _snapshot;
    if (snap == null) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: OutlinedButton.icon(
            onPressed: () => _printDossier(snap),
            icon: const Icon(Icons.print_outlined, size: 15),
            label: Text(context.t('synergy.print_dossier'), style: const TextStyle(fontSize: 11.5)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildBanner(context, snap),
        const SizedBox(height: 14),
        _buildTabs(context),
        const SizedBox(height: 14),
        if (_tab == 'matrix')
          _buildMatrix(context, snap)
        else if (_tab == 'replay')
          RootCauseReplayPanel(onNavigateOrgan: widget.onNavigateOrgan)
        else if (_tab == 'experiments')
          const ExperimentsPanel()
        else
          const LabDriftBriefPanel(),
      ],
    );
  }

  String _trOr(BuildContext context, String key, String fallback) {
    final v = context.t(key);
    return v == key ? fallback : v;
  }

  Future<void> _printDossier(SynergySnapshot snap) async {
    final rows = <Map<String, String>>[];
    rows.add({'label': context.t('export_doc.summary'), 'value': snap.overallScore == null ? '—' : '${snap.overallScore}/100'});
    rows.add({'label': context.t('synergy.oracle'), 'value': '${snap.dataCoverageCount}/${snap.dataCoverageTotal}'});
    rows.add({'label': context.t('caffeine.today_caffeine'), 'value': '${snap.currentCaffeineMg} mg'});
    rows.add({'label': context.t('caffeine.title'), 'value': '${context.t('caffeine.recommended_limit')}: ${snap.bedtimeCaffeineMg} mg @ ${snap.bedtimeHour}:00'});
    for (final i in snap.insights) {
      final title = _trOr(context, i.titleKey, i.title);
      final body = _trOr(context, i.descKey, i.description);
      rows.add({'label': title, 'value': body});
    }
    for (final w in snap.activeInteractions) {
      final text = _trOr(context, w.ruleKey, w.fallbackText);
      rows.add({'label': context.t('synergy.title'), 'value': '$text (${w.matchedItems.join(', ')})'});
    }
    for (final c in snap.correlations) {
      final sum = _trOr(context, c.summaryKey, c.fallbackSummary);
      rows.add({'label': '${c.metricA} ↔ ${c.metricB}', 'value': sum});
    }
    await printDossierPdf(context, title: context.t('export_doc.title'), rows: rows);
  }

  Widget _buildBanner(BuildContext context, SynergySnapshot snap) {
    final c = context.colors;
    final score = snap.overallScore;
    final statusKey = score == null
        ? 'synergy.empty_title'
        : score >= 80
            ? 'dashboard.excellent'
            : score >= 60
                ? 'dashboard.good'
                : score >= 40
                    ? 'dashboard.fair'
                    : 'dashboard.poor';
    final statusColor = score == null
        ? c.textMuted
        : score >= 80
            ? c.statusGood
            : score >= 60
                ? c.brand
                : score >= 40
                    ? c.statusWarn
                    : c.statusBad;

    return OmniCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: CustomPaint(
                  painter: _ScoreRingPainter(
                    value: (score ?? 0) / 100,
                    color: statusColor,
                    track: c.bgTertiary,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          score == null ? '—' : '$score',
                          style: TextStyle(fontSize: score == null ? 26 : 28, fontWeight: FontWeight.w800, color: c.textPrimary, height: 1),
                        ),
                        if (score != null)
                          Text('/100', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: c.textMuted)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            context.t('synergy.oracle').toUpperCase(),
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.4, color: c.brand),
                          ),
                        ),
                        Text(
                          '${context.t('synergy.zero_cloud')} · ${snap.dataCoverageCount}/${snap.dataCoverageTotal}',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c.textMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.t('synergy.title'),
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.textPrimary, height: 1.15),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      context.t('synergy.subtitle'),
                      style: TextStyle(fontSize: 11.5, color: c.textSecondary, height: 1.3),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            context.t(statusKey),
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: statusColor),
                          ),
                        ),
                        if (widget.onOpenQuickLog != null)
                          ElevatedButton.icon(
                            onPressed: widget.onOpenQuickLog,
                            icon: const Icon(Icons.bolt, size: 15),
                            label: Text(context.t('synergy.quick_log_hud'), style: const TextStyle(fontSize: 11.5)),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabs(BuildContext context) {
    final c = context.colors;
    final tabs = [
      {'id': 'matrix', 'label': context.t('intel.tab_matrix'), 'icon': Icons.grid_view_rounded},
      {'id': 'replay', 'label': context.t('intel.tab_replay'), 'icon': Icons.history},
      {'id': 'experiments', 'label': context.t('intel.tab_experiments'), 'icon': Icons.science_outlined},
      {'id': 'labs', 'label': context.t('intel.tab_labs'), 'icon': Icons.description_outlined},
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in tabs)
          GestureDetector(
            onTap: () => setState(() => _tab = t['id'] as String),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: _tab == t['id'] ? c.brand : c.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _tab == t['id'] ? c.brand : c.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(t['icon'] as IconData, size: 14, color: _tab == t['id'] ? c.brandInk : c.textSecondary),
                  const SizedBox(width: 6),
                  Text(
                    t['label'] as String,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _tab == t['id'] ? c.brandInk : c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMatrix(BuildContext context, SynergySnapshot snap) {
    final caffeineCard = _buildCaffeineCard(context, snap);
    final nutrientCard = _buildNutrientCard(context, snap);
    final insights = _buildInsights(context, snap);
    final correlations = _buildCorrelations(context, snap);

    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth >= 820) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: Column(
                children: [
                  caffeineCard,
                  const SizedBox(height: 14),
                  nutrientCard,
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              flex: 7,
              child: Column(
                children: [
                  insights,
                  const SizedBox(height: 14),
                  correlations,
                ],
              ),
            ),
          ],
        );
      }
      return Column(
        children: [
          caffeineCard,
          const SizedBox(height: 14),
          nutrientCard,
          const SizedBox(height: 14),
          insights,
          const SizedBox(height: 14),
          correlations,
        ],
      );
    });
  }

  Widget _buildCaffeineCard(BuildContext context, SynergySnapshot snap) {
    final c = context.colors;
    final bedLabel = '${snap.bedtimeHour.toString().padLeft(2, '0')}:00';
    return OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_cafe_outlined, size: 17, color: c.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t('synergy.caffeine_metabolism'),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary),
                    ),
                    Text(
                      't½ ${snap.halfLifeHours.toStringAsFixed(1)}h · ${context.t('synergy.caffeine_sub')} $bedLabel',
                      style: TextStyle(fontSize: 10.5, color: c.textMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (snap.caffeineWarning ? c.statusWarn : c.statusGood).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  context.t(snap.caffeineWarning ? 'synergy.sleep_impact' : 'synergy.optimal'),
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: snap.caffeineWarning ? c.statusWarn : c.statusGood,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _statBox(
                  context,
                  context.t('synergy.active_in_blood'),
                  '${snap.currentCaffeineMg} mg',
                  c.brand,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statBox(
                  context,
                  '${context.t('synergy.projected_bedtime')} ($bedLabel)',
                  '${snap.bedtimeCaffeineMg} mg',
                  snap.caffeineWarning ? c.statusWarn : c.statusGood,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 132,
            width: double.infinity,
            child: CustomPaint(
              painter: _CaffeineChartPainter(curve: snap.decayCurve, colors: c),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.t('synergy.caffeine_tip'),
            style: TextStyle(fontSize: 11, color: c.textMuted, height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _statBox(BuildContext context, String label, String value, Color valueColor) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: c.bgSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: c.textMuted)),
          const SizedBox(height: 3),
          Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: valueColor)),
        ],
      ),
    );
  }

  Widget _buildNutrientCard(BuildContext context, SynergySnapshot snap) {
    final c = context.colors;
    return OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 17, color: snap.activeInteractions.isEmpty ? c.statusGood : c.statusWarn),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.t('synergy.nutrient_cautions'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary),
                ),
              ),
              Text('${snap.activeInteractions.length}', style: TextStyle(fontSize: 11, color: c.textMuted)),
            ],
          ),
          const SizedBox(height: 10),
          if (snap.activeInteractions.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, size: 15, color: c.statusGood),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.t('synergy.no_interactions_today'),
                      style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                    ),
                  ),
                ],
              ),
            )
          else
            for (final w in snap.activeInteractions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: c.statusWarn.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.statusWarn.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _translated(context, w.ruleKey, w.fallbackText),
                        style: TextStyle(fontSize: 11.5, height: 1.35, color: c.textPrimary, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final item in w.matchedItems)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(6)),
                              child: Text(item, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: c.statusWarn)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  String _translated(BuildContext context, String key, String fallback) {
    final t = context.t(key);
    return t == key ? fallback : t;
  }

  Widget _buildInsights(BuildContext context, SynergySnapshot snap) {
    final c = context.colors;
    return OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_outlined, size: 17, color: c.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.t('synergy.cascade_insights'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary),
                ),
              ),
              Text(
                '${snap.insights.length} ${context.t('synergy.active_notes')}',
                style: TextStyle(fontSize: 10.5, color: c.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!snap.hasAnyData)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.border, style: BorderStyle.solid),
              ),
              child: Column(
                children: [
                  Icon(Icons.insights_outlined, size: 26, color: c.brand),
                  const SizedBox(height: 8),
                  Text(
                    context.t('synergy.empty_title'),
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.t('synergy.empty_desc'),
                    style: TextStyle(fontSize: 11.5, color: c.textMuted),
                    textAlign: TextAlign.center,
                  ),
                  if (widget.onOpenQuickLog != null) ...[
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: widget.onOpenQuickLog,
                      icon: const Icon(Icons.bolt, size: 15),
                      label: Text(context.t('synergy.log_first'), style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ],
              ),
            )
          else if (snap.insights.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.statusGood.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.statusGood.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, size: 17, color: c.statusGood),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t('synergy.optimal_homeostasis'),
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.t('synergy.optimal_homeostasis_desc'),
                          style: TextStyle(fontSize: 11, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            for (final ins in snap.insights)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (ins.category == 'critical' ? c.statusBad : c.statusWarn).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (ins.category == 'critical' ? c.statusBad : c.statusWarn).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 4),
                            decoration: BoxDecoration(
                              color: ins.category == 'critical' ? c.statusBad : c.statusWarn,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _translated(context, ins.titleKey, ins.title),
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.textPrimary),
                            ),
                          ),
                          if (ins.scoreImpact != 0)
                            Text(
                              '${ins.scoreImpact > 0 ? '+' : ''}${ins.scoreImpact}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: ins.scoreImpact < 0 ? c.statusBad : c.statusGood,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        formatTemplate(_translated(context, ins.descKey, ins.description), ins.params),
                        style: TextStyle(fontSize: 12, color: c.textSecondary, height: 1.35),
                      ),
                      if (widget.onNavigateOrgan != null) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _organChip(context, ins.primaryOrgan),
                            if (ins.secondaryOrgan != null) _organChip(context, ins.secondaryOrgan!),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.lightbulb_outline, size: 13, color: c.brand),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  text: '${context.t('synergy.protocol')}: ',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.brand),
                                  children: [
                                    TextSpan(
                                      text: _translated(context, ins.actionKey, ins.actionableStep),
                                      style: TextStyle(fontWeight: FontWeight.w400, color: c.textSecondary),
                                    ),
                                  ],
                                ),
                                style: const TextStyle(height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _organChip(BuildContext context, String organId) {
    final c = context.colors;
    return GestureDetector(
      onTap: () => widget.onNavigateOrgan?.call(organId),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: c.borderMedium),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.t('organs.$organId'),
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c.textSecondary),
            ),
            const SizedBox(width: 3),
            Icon(Icons.chevron_right, size: 12, color: c.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildCorrelations(BuildContext context, SynergySnapshot snap) {
    final c = context.colors;
    return OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.link, size: 17, color: c.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.t('synergy.correlations_title'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary),
                ),
              ),
              Text('${snap.correlations.length}', style: TextStyle(fontSize: 11, color: c.textMuted)),
            ],
          ),
          const SizedBox(height: 10),
          if (snap.correlations.isEmpty)
            Text(
              context.t('synergy.correlations_empty'),
              style: TextStyle(fontSize: 12, color: c.textMuted, height: 1.35),
            )
          else
            LayoutBuilder(builder: (context, constraints) {
              final cols = constraints.maxWidth >= 480 ? 2 : 1;
              final width = (constraints.maxWidth - (cols - 1) * 10) / cols;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final corr in snap.correlations)
                    SizedBox(
                      width: width,
                      child: Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${context.t('organs.${_organForMetric(corr.metricA)}')} ↔ ${context.t('organs.${_organForMetric(corr.metricB)}')}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: (corr.direction == 'positive'
                                            ? c.statusGood
                                            : corr.direction == 'negative'
                                                ? c.statusBad
                                                : c.textMuted)
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${corr.deltaValue >= 0 ? '+' : ''}${corr.deltaValue}${corr.deltaUnit}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: corr.direction == 'positive'
                                          ? c.statusGood
                                          : corr.direction == 'negative'
                                              ? c.statusBad
                                              : c.textMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _translated(context, corr.summaryKey, corr.fallbackSummary),
                              style: TextStyle(fontSize: 11, color: c.textSecondary, height: 1.3),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${corr.daysCompared} ${context.t('common.days')}',
                              style: TextStyle(fontSize: 9.5, color: c.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            }),
        ],
      ),
    );
  }

  String _organForMetric(String metric) {
    switch (metric) {
      case 'caffeine':
        return 'brain';
      case 'sleep':
        return 'brain';
      case 'water':
        return 'kidneys';
      case 'activity':
        return 'muscles';
      case 'glucose':
        return 'pancreas';
      default:
        return 'heart';
    }
  }
}

class _ScoreRingPainter extends CustomPainter {
  final double value;
  final Color color;
  final Color track;
  const _ScoreRingPainter({required this.value, required this.color, required this.track});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;
    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    canvas.drawCircle(center, radius, trackPaint);
    final sweep = (value.clamp(0.0, 1.0)) * 2 * math.pi;
    if (sweep <= 0) return;
    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -math.pi / 2, sweep, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color || oldDelegate.track != track;
}

class _CaffeineChartPainter extends CustomPainter {
  final List<CaffeineCurvePoint> curve;
  final OmniColors colors;
  const _CaffeineChartPainter({required this.curve, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    if (curve.isEmpty) return;
    const leftPad = 4.0;
    const rightPad = 4.0;
    const topPad = 8.0;
    const bottomPad = 18.0;
    final w = size.width - leftPad - rightPad;
    final h = size.height - topPad - bottomPad;
    final maxMg = curve.map((p) => p.mgRemaining).reduce(math.max);
    final maxY = math.max(50, maxMg).toDouble();

    final gridPaint = Paint()
      ..color = colors.border
      ..strokeWidth = 1;
    // horizontal grid lines at 0 and maxY
    for (final f in [0.0, 0.5, 1.0]) {
      final y = topPad + h * (1 - f);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + w, y), gridPaint);
    }

    Offset pointFor(int i, int mg) {
      final x = leftPad + (i / (curve.length - 1)) * w;
      final y = topPad + h - (mg.clamp(0, maxY.toInt()) / maxY) * h;
      return Offset(x, y);
    }

    final linePath = Path();
    for (var i = 0; i < curve.length; i++) {
      final p = pointFor(i, curve[i].mgRemaining);
      if (i == 0) {
        linePath.moveTo(p.dx, p.dy);
      } else {
        linePath.lineTo(p.dx, p.dy);
      }
    }
    final fillPath = Path.from(linePath)
      ..lineTo(leftPad + w, topPad + h)
      ..lineTo(leftPad, topPad + h)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [colors.brand.withValues(alpha: 0.28), colors.brand.withValues(alpha: 0.02)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..color = colors.brand
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // 50 mg threshold dashed line
    if (maxY > 50) {
      final y50 = topPad + h - (50 / maxY) * h;
      final dashPaint = Paint()
        ..color = colors.statusWarn.withValues(alpha: 0.7)
        ..strokeWidth = 1;
      for (var x = leftPad; x < leftPad + w; x += 6) {
        canvas.drawLine(Offset(x, y50), Offset(math.min(x + 3, leftPad + w), y50), dashPaint);
      }
    }

    // bedtime marker
    for (var i = 0; i < curve.length; i++) {
      if (curve[i].isBedtime) {
        final p = pointFor(i, curve[i].mgRemaining);
        final dashPaint = Paint()
          ..color = colors.textMuted.withValues(alpha: 0.6)
          ..strokeWidth = 1;
        for (var y = topPad; y < topPad + h; y += 5) {
          canvas.drawLine(Offset(p.dx, y), Offset(p.dx, math.min(y + 3, topPad + h)), dashPaint);
        }
        canvas.drawCircle(p, 3.4, Paint()..color = colors.statusWarn);
        break;
      }
    }

    // X axis clock labels every 3 hours
    for (var i = 0; i < curve.length; i += 3) {
      final x = leftPad + (i / (curve.length - 1)) * w;
      final tp = TextPainter(
        text: TextSpan(
          text: curve[i].clockLabel,
          style: TextStyle(fontSize: 9, color: colors.textMuted, fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (x - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(dx, size.height - bottomPad + 5));
    }
  }

  @override
  bool shouldRepaint(covariant _CaffeineChartPainter oldDelegate) => true;
}

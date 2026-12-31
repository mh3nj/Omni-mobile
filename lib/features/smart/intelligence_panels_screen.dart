import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/services/data_portability.dart';
import '../../core/services/intelligence_engine.dart';
import '../../core/storage/omni_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

String _evTitle(BuildContext context, ReplayEvent ev) =>
    (ev.titleKey == null ? ev.title : context.t(ev.titleKey!, ev.params))
        .trim();

String _evSummary(BuildContext context, ReplayEvent ev) {
  if (ev.category == 'food' && ev.params.containsKey('carbs')) {
    final parts = <String>[];
    final kcal = ev.params['calories'] ?? '';
    final carbs = ev.params['carbs'] ?? '';
    final notes = ev.params['notes'] ?? '';
    if (kcal.isNotEmpty)
      parts.add(context.t('intel.event_food_kcal', {'value': kcal}));
    if (carbs.isNotEmpty)
      parts.add(context.t('intel.event_food_carbs', {'value': carbs}));
    if (notes.isNotEmpty) parts.add(notes);
    return parts.join(' · ');
  }
  return ev.summaryKey == null
      ? ev.summary
      : context.t(ev.summaryKey!, ev.params);
}

/// Three evidence-first offline intelligence panels ported from
/// `IntelligencePanels.tsx`: 72h root-cause replay, N-of-1 experiments,
/// and lab drift velocity + doctor visit brief. All read real local data.

String _relativeOffset(int triggerMs, int eventMs) {
  final diffMin = ((triggerMs - eventMs) / 60000).round().clamp(0, 1 << 30);
  if (diffMin < 60) return '-${diffMin}m';
  final h = diffMin ~/ 60;
  final m = diffMin % 60;
  if (h < 24) return m > 0 ? '-${h}h ${m}m' : '-${h}h';
  final d = h ~/ 24;
  final remH = h % 24;
  return remH > 0 ? '-${d}d ${remH}h' : '-${d}d';
}

IconData _categoryIcon(String category) {
  switch (category) {
    case 'bp':
      return Icons.favorite_outline;
    case 'glucose':
      return Icons.water_drop_outlined;
    case 'sleep':
      return Icons.bedtime_outlined;
    case 'water':
      return Icons.local_drink_outlined;
    case 'caffeine':
      return Icons.local_cafe_outlined;
    case 'food':
      return Icons.restaurant_outlined;
    case 'pills':
      return Icons.medication_outlined;
    case 'activity':
      return Icons.directions_run_outlined;
    case 'symptom':
      return Icons.health_and_safety_outlined;
    case 'lab':
      return Icons.science_outlined;
    default:
      return Icons.circle_outlined;
  }
}

// ─────────────────────────────────────────────────────────────
// 1. 72-HOUR ROOT-CAUSE REPLAY PANEL
// ─────────────────────────────────────────────────────────────

class RootCauseReplayPanel extends StatefulWidget {
  final void Function(String organId)? onNavigateOrgan;
  const RootCauseReplayPanel({super.key, this.onNavigateOrgan});

  @override
  State<RootCauseReplayPanel> createState() => _RootCauseReplayPanelState();
}

class _RootCauseReplayPanelState extends State<RootCauseReplayPanel> {
  List<ReplayEvent> _events = [];
  List<ReplayEvent> _triggers = [];
  String? _selectedId;
  int _windowHours = 72;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final events = IntelligenceEngine.loadAllReplayEvents();
    final triggers = IntelligenceEngine.getReplayTriggers(events);
    setState(() {
      _events = events;
      _triggers = triggers;
      if (_selectedId != null && !triggers.any((e) => e.id == _selectedId)) {
        _selectedId = null;
      }
    });
  }

  Color _severityColor(BuildContext context, String severity) {
    final c = context.colors;
    if (severity == 'critical') return c.statusBad;
    if (severity == 'warn') return c.statusWarn;
    return c.statusGood;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_events.isEmpty) {
      return OmniCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.history, size: 30, color: c.brand),
            const SizedBox(height: 10),
            Text(
              context.t('intel.replay_empty_title'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              context.t('intel.replay_empty_desc'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: c.textMuted),
            ),
          ],
        ),
      );
    }

    final activeTrigger = _triggers.firstWhere(
      (e) => e.id == _selectedId,
      orElse: () => _triggers.first,
    );
    final replay = IntelligenceEngine.buildRootCauseReplay(
        _events, activeTrigger,
        windowHours: _windowHours);

    final triggerList = OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.t('intel.select_trigger').toUpperCase(),
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: c.textMuted),
                ),
              ),
              Text('${_triggers.length}',
                  style: TextStyle(fontSize: 11, color: c.textMuted)),
            ],
          ),
          const SizedBox(height: 10),
          for (final ev in _triggers)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _selectedId = ev.id),
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: activeTrigger.id == ev.id
                        ? c.accentSoft
                        : c.bgSecondary,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: activeTrigger.id == ev.id ? c.brand : c.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                            color: _severityColor(context, ev.severity),
                            shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _evTitle(context, ev),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.textPrimary),
                                  ),
                                ),
                                Text(
                                  ev.isoDate.length >= 10
                                      ? ev.isoDate.substring(5, 10)
                                      : '',
                                  style: TextStyle(
                                      fontSize: 10, color: c.textMuted),
                                ),
                              ],
                            ),
                            if (_evSummary(context, ev).isNotEmpty)
                              Text(
                                _evSummary(context, ev),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11, color: c.textSecondary),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final summary = replay.summary;
    final feed = OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history, size: 17, color: c.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t('intel.replay_title'),
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary),
                    ),
                    Text(
                      '${_evTitle(context, activeTrigger)} · ${activeTrigger.isoDate.length >= 16 ? activeTrigger.isoDate.substring(0, 16).replaceFirst('T', ' ') : activeTrigger.isoDate}',
                      style: TextStyle(fontSize: 11, color: c.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final hrs in const [6, 24, 48, 72])
                GestureDetector(
                  onTap: () => setState(() => _windowHours = hrs),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _windowHours == hrs ? c.brand : c.bgSecondary,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: _windowHours == hrs ? c.brand : c.border),
                    ),
                    child: Text(
                      '${hrs}h',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color:
                            _windowHours == hrs ? c.brandInk : c.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, constraints) {
            final width = (constraints.maxWidth - 8) / 2;
            final items = [
              {
                'label': context.t('intel.stat_caffeine'),
                'value': '${summary.caffeineMg.round()} mg',
                'icon': Icons.local_cafe_outlined
              },
              {
                'label': context.t('intel.stat_water'),
                'value': '${summary.waterMl.round()} ml',
                'icon': Icons.local_drink_outlined
              },
              {
                'label': context.t('intel.stat_sleep'),
                'value': summary.avgSleepHours != null
                    ? '${summary.avgSleepHours} h'
                    : '—',
                'icon': Icons.bedtime_outlined,
              },
              {
                'label': context.t('intel.stat_pills'),
                'value': '${summary.pillsTaken} / ${summary.mealsLogged}',
                'icon': Icons.medication_outlined,
              },
            ];
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in items)
                  Container(
                    width: width,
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
                            Icon(item['icon'] as IconData,
                                size: 13, color: c.brand),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item['label'] as String,
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: c.textMuted),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item['value'] as String,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          }),
          const SizedBox(height: 14),
          if (replay.precedingEvents.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: c.borderMedium, style: BorderStyle.solid),
              ),
              child: Text(
                context.t('intel.replay_none_in_window'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: c.textMuted),
              ),
            )
          else
            for (final ev in replay.precedingEvents)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: ev.severity == 'critical'
                        ? c.statusBad.withValues(alpha: 0.1)
                        : ev.severity == 'warn'
                            ? c.statusWarn.withValues(alpha: 0.1)
                            : c.bgSecondary,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          _relativeOffset(
                              replay.trigger.timestampMs, ev.timestampMs),
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: c.textSecondary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(_categoryIcon(ev.category),
                          size: 14, color: c.brand),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _evTitle(context, ev),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary),
                            ),
                            if (_evSummary(context, ev).isNotEmpty)
                              Text(
                                _evSummary(context, ev),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11, color: c.textSecondary),
                              ),
                          ],
                        ),
                      ),
                      if (widget.onNavigateOrgan != null)
                        GestureDetector(
                          onTap: () => widget.onNavigateOrgan!(ev.organId),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: c.borderMedium),
                            ),
                            child: Text(
                              context.t('organs.${ev.organId}'),
                              style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: c.textSecondary),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );

    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth >= 780) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 4, child: triggerList),
            const SizedBox(width: 14),
            Expanded(flex: 8, child: feed),
          ],
        );
      }
      return Column(
        children: [
          triggerList,
          const SizedBox(height: 14),
          feed,
        ],
      );
    });
  }
}

// ─────────────────────────────────────────────────────────────
// 2. N-OF-1 SELF-EXPERIMENT PANEL
// ─────────────────────────────────────────────────────────────

class ExperimentsPanel extends StatefulWidget {
  const ExperimentsPanel({super.key});

  @override
  State<ExperimentsPanel> createState() => _ExperimentsPanelState();
}

class _ExperimentsPanelState extends State<ExperimentsPanel> {
  List<ExperimentDefinition> _experiments = [];
  bool _loaded = false;
  bool _showForm = false;
  final _titleController = TextEditingController();
  final _hypothesisController = TextEditingController();
  final _durationController = TextEditingController(text: '14');
  String _metric = 'sleep_quality';
  String _goalDirection = 'higher';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _hypothesisController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final list = IntelligenceEngine.loadExperiments();
    if (mounted) {
      setState(() {
        _experiments = list;
        _loaded = true;
      });
    }
  }

  Future<void> _createExperiment({
    required String title,
    required String hypothesis,
    required String metric,
    required String goalDirection,
    required int durationDays,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return;
    final item = ExperimentDefinition(
      id: 'exp-${DateTime.now().millisecondsSinceEpoch}',
      title: cleanTitle,
      hypothesis: hypothesis.trim(),
      metric: metric,
      goalDirection: goalDirection,
      startDate: OmniData.todayYmd(),
      durationDays: durationDays.clamp(7, 30),
      status: 'active',
      createdAt: DateTime.now().toIso8601String(),
    );
    final next = [item, ..._experiments];
    setState(() {
      _experiments = next;
      _titleController.clear();
      _hypothesisController.clear();
      _showForm = false;
    });
    await IntelligenceEngine.saveExperiments(next);
  }

  Future<void> _toggleComplete(String id) async {
    final next = _experiments
        .map((e) => e.id == id
            ? e.copyWith(
                status: e.status == 'completed' ? 'active' : 'completed',
                updatedAt: DateTime.now().toIso8601String(),
              )
            : e)
        .toList();
    setState(() => _experiments = next);
    await IntelligenceEngine.saveExperiments(next);
  }

  Future<void> _removeExperiment(String id) async {
    final next = _experiments.where((e) => e.id != id).toList();
    setState(() => _experiments = next);
    await IntelligenceEngine.saveExperiments(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: CircularProgressIndicator()));
    }
    final today = OmniData.todayYmd();
    final evaluations = _experiments
        .map((e) => IntelligenceEngine.evaluateExperiment(e, today))
        .toList();

    final header = OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.science_outlined, size: 17, color: c.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t('intel.exp_title'),
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(context.t('intel.exp_subtitle'),
                        style: TextStyle(fontSize: 11.5, color: c.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton(
                onPressed: () => setState(() => _showForm = !_showForm),
                style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10)),
                child: Text(
                  _showForm
                      ? context.t('common.cancel')
                      : '+ ${context.t('intel.exp_new')}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              for (final tpl in kExperimentTemplates)
                OutlinedButton(
                  onPressed: () => _createExperiment(
                    title: context.t(tpl.titleKey),
                    hypothesis: context.t(tpl.hypothesisKey),
                    metric: tpl.metric,
                    goalDirection: tpl.goalDirection,
                    durationDays: tpl.durationDays,
                  ),
                  style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10)),
                  child: Text(
                    context.t('intel.exp_template_button', {
                      'title': context.t(tpl.titleKey),
                      'days': '${tpl.durationDays}'
                    }),
                    style: const TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          if (_showForm) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.borderMedium),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _titleController,
                    decoration: InputDecoration(
                      hintText: context.t('intel.exp_name_placeholder'),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _hypothesisController,
                    decoration: InputDecoration(
                      hintText: context.t('intel.exp_hyp_placeholder'),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _metric,
                    isExpanded: true,
                    decoration: const InputDecoration(isDense: true),
                    items: [
                      for (final entry in kExperimentMetricMeta.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(
                              '${context.t('intel.metric_${entry.key}')} (${entry.value.unit})',
                              style: const TextStyle(fontSize: 12)),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _metric = v;
                        _goalDirection =
                            kExperimentMetricMeta[v]?.defaultGoal ?? 'higher';
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _goalDirection,
                          isExpanded: true,
                          decoration: const InputDecoration(isDense: true),
                          items: [
                            DropdownMenuItem(
                              value: 'higher',
                              child: Text(context.t('intel.exp_goal_higher'),
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis),
                            ),
                            DropdownMenuItem(
                              value: 'lower',
                              child: Text(context.t('intel.exp_goal_lower'),
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _goalDirection = v ?? 'higher'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 86,
                        child: TextField(
                          controller: _durationController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              isDense: true, suffixText: 'd'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: () {
                        final days =
                            int.tryParse(_durationController.text.trim()) ?? 14;
                        _createExperiment(
                          title: _titleController.text,
                          hypothesis: _hypothesisController.text,
                          metric: _metric,
                          goalDirection: _goalDirection,
                          durationDays: days,
                        );
                      },
                      child: Text(context.t('intel.exp_start')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    if (evaluations.isEmpty) {
      return Column(
        children: [
          header,
          const SizedBox(height: 14),
          OmniCard(
            padding: const EdgeInsets.all(20),
            child: Text(
              context.t('intel.exp_empty'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: c.textMuted),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, constraints) {
          final cols = constraints.maxWidth >= 720 ? 2 : 1;
          final width = (constraints.maxWidth - (cols - 1) * 12) / cols;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final ev in evaluations)
                SizedBox(width: width, child: _buildEvalCard(context, ev)),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildEvalCard(BuildContext context, ExperimentEvaluation ev) {
    final c = context.colors;
    final Color verdictColor;
    switch (ev.verdict) {
      case 'improved':
        verdictColor = c.statusGood;
        break;
      case 'worsened':
        verdictColor = c.statusBad;
        break;
      case 'neutral':
        verdictColor = c.textSecondary;
        break;
      default:
        verdictColor = c.statusWarn;
    }
    final meta = kExperimentMetricMeta[ev.experiment.metric];
    final isDone = ev.experiment.status == 'completed';

    return OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ev.experiment.title,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${meta != null ? context.t('intel.metric_${ev.experiment.metric}') : ev.experiment.metric} · ${ev.experiment.startDate} → ${ev.endDate}',
                      style: TextStyle(fontSize: 11, color: c.textMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: verdictColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  context.t('intel.verdict_${ev.verdict}'),
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: verdictColor),
                ),
              ),
            ],
          ),
          if (ev.experiment.hypothesis.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(ev.experiment.hypothesis,
                style: TextStyle(fontSize: 12, color: c.textSecondary)),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Day ${ev.daysElapsed}/${ev.experiment.durationDays}',
                  style: TextStyle(fontSize: 10.5, color: c.textMuted),
                ),
              ),
              Text('${ev.progressPct}%',
                  style: TextStyle(fontSize: 10.5, color: c.textMuted)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ev.progressPct / 100,
              minHeight: 5,
              backgroundColor: c.bgTertiary,
              valueColor: AlwaysStoppedAnimation(c.brand),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _evalStat(
                  context,
                  '${context.t('intel.exp_baseline')} (n=${ev.baselineCount})',
                  ev.baselineMean != null
                      ? '${ev.baselineMean}${ev.unit}'
                      : '—',
                  c.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _evalStat(
                  context,
                  '${context.t('intel.exp_trial')} (n=${ev.trialCount})',
                  ev.trialMean != null ? '${ev.trialMean}${ev.unit}' : '—',
                  c.brand,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _evalStat(
                  context,
                  context.t('intel.exp_effect'),
                  ev.delta != null
                      ? '${ev.delta! >= 0 ? '+' : ''}${ev.delta}${ev.cohenD != null ? ' (${ev.cohenD})' : ''}'
                      : '—',
                  verdictColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${context.t('intel.exp_confidence')}: ${ev.confidence}',
                  style: TextStyle(fontSize: 11, color: c.textMuted),
                ),
              ),
              OutlinedButton(
                onPressed: () => _toggleComplete(ev.experiment.id),
                style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero),
                child: Text(
                  isDone
                      ? context.t('intel.exp_reopen')
                      : context.t('intel.exp_finish'),
                  style: const TextStyle(
                      fontSize: 10.5, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => _removeExperiment(ev.experiment.id),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child:
                      Icon(Icons.delete_outline, size: 17, color: c.statusBad),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _evalStat(
      BuildContext context, String label, String value, Color valueColor) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.bgSecondary,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 9.5, color: c.textMuted)),
          const SizedBox(height: 3),
          Text(value,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: valueColor)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// 3. LAB DRIFT VELOCITY & DOCTOR VISIT BRIEF PANEL
// ─────────────────────────────────────────────────────────────

class LabDriftBriefPanel extends StatefulWidget {
  const LabDriftBriefPanel({super.key});

  @override
  State<LabDriftBriefPanel> createState() => _LabDriftBriefPanelState();
}

class _LabDriftBriefPanelState extends State<LabDriftBriefPanel> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = OmniData.todayYmd();
    final brief = IntelligenceEngine.buildDoctorVisitBrief(today);
    final markdown = IntelligenceEngine.formatVisitBriefMarkdown(brief);

    final labCard = OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.show_chart, size: 17, color: c.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('intel.lab_title'),
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary)),
                    const SizedBox(height: 2),
                    Text(context.t('intel.lab_subtitle'),
                        style: TextStyle(fontSize: 11.5, color: c.textMuted)),
                  ],
                ),
              ),
              Text('${brief.labDrifts.length}',
                  style: TextStyle(fontSize: 11, color: c.textMuted)),
            ],
          ),
          const SizedBox(height: 12),
          if (brief.labDrifts.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.borderMedium),
              ),
              child: Text(
                context.t('intel.lab_empty'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: c.textMuted),
              ),
            )
          else
            for (final m in brief.labDrifts)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    m.testName,
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.textPrimary),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _statusBadge(context, m.status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 10,
                              runSpacing: 2,
                              children: [
                                Text(
                                  '${m.latestValue.toStringAsFixed(m.latestValue == m.latestValue.roundToDouble() ? 0 : 1)} ${m.unit}',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: c.textPrimary),
                                ),
                                if (m.slopePerMonth != null)
                                  Text(
                                    '${m.slopePerMonth! >= 0 ? '+' : ''}${m.slopePerMonth} ${m.unit}/mo',
                                    style: TextStyle(
                                        fontSize: 11.5, color: c.textSecondary),
                                  ),
                                if (m.projectedDaysToBoundary != null)
                                  Text(
                                    '~${m.projectedDaysToBoundary}d → ${m.boundarySide}',
                                    style: TextStyle(
                                        fontSize: 11.5, color: c.statusWarn),
                                  ),
                                if (m.points.isNotEmpty)
                                  Text(
                                    '${context.t('export_doc.date')}: ${m.points.last.date}',
                                    style: TextStyle(
                                        fontSize: 10.5, color: c.textMuted),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 84,
                        height: 30,
                        child:
                            CustomPaint(painter: _DriftSparklinePainter(m, c)),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );

    final briefCard = OmniCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.description_outlined, size: 17, color: c.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('intel.brief_title'),
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary)),
                    const SizedBox(height: 2),
                    Text(context.t('intel.brief_subtitle'),
                        style: TextStyle(fontSize: 11.5, color: c.textMuted)),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: markdown));
                  if (!mounted) return;
                  setState(() => _copied = true);
                  Future.delayed(const Duration(seconds: 2), () {
                    if (mounted) setState(() => _copied = false);
                  });
                },
                icon:
                    Icon(_copied ? Icons.check : Icons.copy_outlined, size: 14),
                label: Text(
                    _copied
                        ? context.t('common.copied')
                        : context.t('common.copy'),
                    style: const TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                try {
                  await printClinicalDossier(context);
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('${context.t('common.error')}: $e')));
                }
              },
              icon: const Icon(Icons.print_outlined, size: 16),
              label: Text(context.t('synergy.print_dossier'),
                  style: const TextStyle(fontSize: 12.5)),
            ),
          ),
          const SizedBox(height: 12),
          if (brief.synergyAlerts.isNotEmpty) ...[
            _briefSection(
              context,
              context.t('intel.brief_alerts'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final a in brief.synergyAlerts)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 7),
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: (a['category'] == 'critical'
                                ? c.statusBad
                                : c.statusWarn)
                            .withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: (a['category'] == 'critical'
                                  ? c.statusBad
                                  : c.statusWarn)
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${(a['category'] ?? 'warning').toString().toUpperCase()} · ${a['title']}',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary),
                          ),
                          if ((a['description'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(a['description']!,
                                style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.3,
                                    color: c.textSecondary)),
                          ],
                          if ((a['action'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                                '${context.t('synergy.protocol')}: ${a['action']}',
                                style: TextStyle(
                                    fontSize: 11, height: 1.3, color: c.brand)),
                          ],
                          if ((a['at'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(a['at']!,
                                style: TextStyle(
                                    fontSize: 10, color: c.textMuted)),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (brief.vitals.isNotEmpty) ...[
            _briefSection(
              context,
              context.t('intel.brief_vitals'),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  for (final v in brief.vitals)
                    Text.rich(
                      TextSpan(
                        text: '${v['label']}: ',
                        style: TextStyle(fontSize: 12, color: c.textSecondary),
                        children: [
                          TextSpan(
                            text:
                                '${v['value']}${(v['at'] ?? '').toString().isNotEmpty ? ' (${v['at']})' : ''}',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (brief.activeMeds.isNotEmpty) ...[
            _briefSection(
              context,
              context.t('intel.brief_meds'),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in brief.activeMeds)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: c.border),
                      ),
                      child: Text(
                        '${m['name']}${(m['dosage'] ?? '').isNotEmpty ? ' · ${m['dosage']}' : ''}${(m['at'] ?? '').toString().isNotEmpty ? ' · ${m['at']}' : ''}',
                        style: TextStyle(fontSize: 11, color: c.textPrimary),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (brief.organSummaries.isNotEmpty) ...[
            _briefSection(
              context,
              context.t('intel.brief_organs'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final os in brief.organSummaries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text.rich(
                        TextSpan(
                          text: '${os['label']}: ',
                          style:
                              TextStyle(fontSize: 11.5, color: c.textSecondary),
                          children: [
                            TextSpan(
                              text:
                                  '${os['detail']}${(os['at'] ?? '').toString().isNotEmpty ? ' · ${os['at']}' : ''}',
                              style: TextStyle(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (brief.drugCautions.isNotEmpty) ...[
            _briefSection(
              context,
              context.t('intel.brief_cautions'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final caution in brief.drugCautions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $caution',
                          style: TextStyle(
                              fontSize: 11.5,
                              height: 1.3,
                              color: c.textSecondary)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (brief.correlations.isNotEmpty) ...[
            _briefSection(
              context,
              context.t('intel.brief_correlations'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final corr in brief.correlations)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '${corr['label']}: ${corr['delta']}${(corr['summary'] ?? '').toString().isNotEmpty ? ' · ${corr['summary']}' : ''}${(corr['at'] ?? '').toString().isNotEmpty ? ' (${corr['at']})' : ''}',
                        style: TextStyle(
                            fontSize: 11.5,
                            height: 1.3,
                            color: c.textSecondary),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (brief.experiments.isNotEmpty) ...[
            _briefSection(
              context,
              context.t('intel.brief_experiments'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final exp in brief.experiments)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '${exp['title']}: ${exp['verdict']} (${exp['deltaText']})${(exp['startDate'] ?? '').toString().isNotEmpty ? ' · ${exp['startDate']}' : ''}',
                        style: TextStyle(
                            fontSize: 11.5,
                            height: 1.3,
                            color: c.textSecondary),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.brand.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t('intel.brief_questions').toUpperCase(),
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: c.brand),
                ),
                const SizedBox(height: 6),
                for (var i = 0; i < brief.suggestedQuestions.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${i + 1}. ${brief.suggestedQuestions[i]}',
                      style: TextStyle(
                          fontSize: 12, height: 1.35, color: c.textPrimary),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth >= 820) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: labCard),
            const SizedBox(width: 14),
            Expanded(child: briefCard),
          ],
        );
      }
      return Column(
        children: [
          labCard,
          const SizedBox(height: 14),
          briefCard,
        ],
      );
    });
  }

  Widget _briefSection(BuildContext context, String title, Widget child) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: c.bgSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: c.textMuted),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  Widget _statusBadge(BuildContext context, String status) {
    final c = context.colors;
    final Color color;
    final String label;
    if (status == 'out_of_range') {
      color = c.statusBad;
      label = context.t('intel.lab_out');
    } else if (status == 'drifting_toward_high' ||
        status == 'drifting_toward_low') {
      color = c.statusWarn;
      label = context.t('intel.lab_drifting');
    } else {
      color = c.statusGood;
      label = context.t('intel.lab_stable');
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: TextStyle(
              fontSize: 9.5, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

class _DriftSparklinePainter extends CustomPainter {
  final LabDriftMarker marker;
  final OmniColors colors;
  const _DriftSparklinePainter(this.marker, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    if (marker.points.length < 2) return;
    final vals = marker.points.map((p) => p.value).toList();
    var min = vals.reduce((a, b) => a < b ? a : b);
    var max = vals.reduce((a, b) => a > b ? a : b);
    if (marker.normalMin != null && marker.normalMin! < min)
      min = marker.normalMin!;
    if (marker.normalMax != null && marker.normalMax! > max)
      max = marker.normalMax!;
    final span = (max - min).abs() < 0.01 ? 0.01 : (max - min);
    final w = size.width;
    final h = size.height;
    const pad = 4.0;

    if (marker.normalMax != null) {
      final y = pad +
          (h - pad * 2) -
          ((marker.normalMax! - min) / span) * (h - pad * 2);
      final paint = Paint()
        ..color = colors.borderMedium
        ..strokeWidth = 1;
      for (var x = 0.0; x < w; x += 5) {
        canvas.drawLine(Offset(x, y), Offset(x + 3, y), paint);
      }
    }

    final Color stroke;
    if (marker.status == 'out_of_range') {
      stroke = colors.statusBad;
    } else if (marker.status == 'drifting_toward_high' ||
        marker.status == 'drifting_toward_low') {
      stroke = colors.statusWarn;
    } else {
      stroke = colors.brand;
    }

    final path = Path();
    Offset? last;
    for (var i = 0; i < marker.points.length; i++) {
      final x = pad + (i / (marker.points.length - 1)) * (w - pad * 2);
      final y = pad +
          (h - pad * 2) -
          ((marker.points[i].value - min) / span) * (h - pad * 2);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      last = Offset(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = stroke
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (last != null) {
      canvas.drawCircle(last, 2.6, Paint()..color = stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _DriftSparklinePainter oldDelegate) => true;
}

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_lungs';

class LungsTrackerScreen extends StatefulWidget {
  const LungsTrackerScreen({super.key});

  @override
  State<LungsTrackerScreen> createState() => _LungsTrackerScreenState();
}

class _LungsTrackerScreenState extends State<LungsTrackerScreen> {
  List<Map<String, dynamic>> _logs = [];
  bool _loaded = false;
  String _date = todayYmd();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    raw.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    if (mounted) setState(() { _logs = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _logs);

  List<FieldDef> _fields() {
    final sym = ['shortness_of_breath', 'chest_tightness', 'wheezing', 'chronic_cough', 'fatigue', 'chest_pain', 'mucus', 'breath_exertion', 'night_sweats', 'hoarse_voice'];
    return [
      const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
      const FieldDef('oxygenSaturation', FieldKind.integer, labelKey: 'lungs.oxygen_saturation', hintKey: 'lungs.oxygen_placeholder'),
      const FieldDef('restingBreathRate', FieldKind.integer, labelKey: 'lungs.resting_breath_rate', hintKey: 'lungs.resting_breath_placeholder'),
      const FieldDef('exerciseBreathRate', FieldKind.integer, labelKey: 'lungs.exercise_breath_rate', hintKey: 'lungs.exercise_breath_placeholder'),
      const FieldDef('breathingExercises', FieldKind.toggle, labelKey: 'lungs.breathing_exercises_done'),
      const FieldDef('exerciseMinutes', FieldKind.integer, labelKey: 'lungs.pulmonary_exercise', hintKey: 'lungs.exercise_minutes_placeholder'),
      const FieldDef('smokingStatus', FieldKind.choice, labelKey: 'lungs.smoking_status', options: [
        FieldOption('none', 'lungs.smoking.none'),
        FieldOption('light', 'lungs.smoking.light'),
        FieldOption('moderate', 'lungs.smoking.moderate'),
        FieldOption('heavy', 'lungs.smoking.heavy'),
      ]),
      const FieldDef('coughType', FieldKind.choice, labelKey: 'lungs.cough_type', options: [
        FieldOption('none', 'lungs.cough.none'),
        FieldOption('dry', 'lungs.cough.dry'),
        FieldOption('chronic', 'lungs.cough.chronic'),
      ]),
      FieldDef('symptoms', FieldKind.multiChoice, labelKey: 'lungs.symptoms_title', storeLabel: true, options: prefixOptions('lungs.symptoms', sym)),
      const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
    ];
  }

  Map<String, dynamic> _defaults() => {
        'date': _date,
        'oxygenSaturation': null,
        'restingBreathRate': null,
        'exerciseBreathRate': null,
        'breathingExercises': false,
        'exerciseMinutes': null,
        'symptoms': <String>[],
        'smokingStatus': 'none',
        'coughType': 'none',
        'notes': '',
      };

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _logs) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final res = await showParityForm(context, titleKey: existing != null ? 'lungs.edit_log' : 'lungs.add_log', fields: _fields(), initial: {..._defaults(), if (existing != null) ...existing});
    if (res == null) return;
    final entry = {...res, 'id': existing?['id'] ?? newId()};
    if (entry['smokingStatus'] == null) entry['smokingStatus'] = 'none';
    if (entry['coughType'] == null) entry['coughType'] = 'none';
    if (entry['symptoms'] == null) entry['symptoms'] = <String>[];
    setState(() {
      _logs.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _logs.insert(0, entry);
      _logs.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      _date = entry['date']?.toString() ?? _date;
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _logs.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  int get _streak {
    var s = 0;
    for (final l in _logs) {
      if (l['smokingStatus'] == 'none') {
        s++;
      } else {
        break;
      }
    }
    return s;
  }

  int get _avgO2 {
    final vals = _logs.map((e) => e['oxygenSaturation']).whereType<num>().toList();
    if (vals.isEmpty) return 0;
    return (vals.reduce((a, b) => a + b) / vals.length).round();
  }

  List<Object> _status(BuildContext context) {
    if (_logs.isEmpty) return [context.t('lungs.no_data'), context.colors.textMuted];
    final l = _logs.first;
    final o2 = (l['oxygenSaturation'] as num?)?.toInt();
    final symCount = ((l['symptoms'] as List?) ?? const []).length;
    if (o2 != null && o2 > 0 && o2 < 94) return [context.t('lungs.low_oxygen'), context.colors.statusBad];
    if (symCount > 2) return [context.t('lungs.multiple_symptoms'), context.colors.statusWarn];
    if (l['smokingStatus'] != 'none' && l['smokingStatus'] != null) return [context.t('lungs.smoking_risk'), context.colors.statusWarn];
    return [context.t('lungs.good'), context.colors.statusGood];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final status = _status(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'organs.lungs', icon: Icons.air_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('lungs.add_log'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('lungs.respiratory_health'), value: status[0] as String, valueColor: status[1] as Color),
          parityStat(context, label: context.t('lungs.non_smoking_streak'), value: '$_streak ${context.t('common.days')}'),
          parityStat(context, label: context.t('lungs.avg_oxygen'), value: '$_avgO2 %'),
          parityStat(context, label: context.t('lungs.total_logs'), value: '${_logs.length}'),
        ]),
        const SizedBox(height: 10),
        Text('${context.t('lungs.target_oxygen')}: ≥ 95%', style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
        const SizedBox(height: 16),
        Text('${context.t('lungs.history')} (${_logs.length} ${context.t('lungs.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_logs.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('lungs.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final l in _logs)
            parityLogRow(
              context,
              title: fmtDateShort(context, (l['date'] ?? '').toString()),
              subtitle: 'O2 ${l['oxygenSaturation'] ?? '-'}% · ${context.t('lungs.smoking_status')}: ${context.t('lungs.smoking.${l['smokingStatus'] ?? 'none'}')} · ${context.t('lungs.cough_type')}: ${context.t('lungs.cough.${l['coughType'] ?? 'none'}')}${((l['symptoms'] as List?) ?? const []).isNotEmpty ? '\n${(l['symptoms'] as List).join(', ')}' : ''}${(l['notes'] ?? '').toString().isNotEmpty ? '\n${l['notes']}' : ''}',
              onEdit: () => _openForm(edit: l),
              onDelete: () => _delete(l),
            ),
        parityTip(context, 'lungs'),
      ],
    );
  }
}

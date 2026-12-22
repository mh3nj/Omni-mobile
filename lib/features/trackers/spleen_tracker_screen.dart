import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_spleen';

class SpleenTrackerScreen extends StatefulWidget {
  const SpleenTrackerScreen({super.key});

  @override
  State<SpleenTrackerScreen> createState() => _SpleenTrackerScreenState();
}

class _SpleenTrackerScreenState extends State<SpleenTrackerScreen> {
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
    final sym = ['fatigue', 'easy_bruising', 'frequent_infections', 'abdominal_pain', 'early_fullness', 'anemia', 'pale_skin', 'night_sweats', 'swollen_lymph_nodes', 'unexplained_weight_loss'];
    return [
      const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
      const FieldDef('plateletCount', FieldKind.integer, labelKey: 'spleen.platelets', hintKey: 'spleen.platelets_placeholder'),
      const FieldDef('whiteBloodCellCount', FieldKind.decimal, labelKey: 'spleen.wbc', hintKey: 'spleen.wbc_placeholder'),
      const FieldDef('hemoglobinLevel', FieldKind.decimal, labelKey: 'spleen.hemoglobin', hintKey: 'spleen.hemoglobin_placeholder'),
      const FieldDef('immuneStatus', FieldKind.choice, labelKey: 'spleen.immune_status', options: [
        FieldOption('normal', 'spleen.immune.normal'),
        FieldOption('weakened', 'spleen.immune.weakened'),
        FieldOption('compromised', 'spleen.immune.compromised'),
      ]),
      const FieldDef('recentInfection', FieldKind.toggle, labelKey: 'spleen.recent_infection'),
      const FieldDef('bruisingEasy', FieldKind.toggle, labelKey: 'spleen.easy_bruising'),
      const FieldDef('fatigueLevel', FieldKind.slider, labelKey: 'spleen.fatigue_level', min: 1, max: 10, divisions: 9),
      FieldDef('symptoms', FieldKind.multiChoice, labelKey: 'spleen.symptoms_title', storeLabel: true, options: prefixOptions('spleen.symptoms', sym)),
      const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
    ];
  }

  Map<String, dynamic> _defaults() => {
        'date': _date,
        'plateletCount': null,
        'whiteBloodCellCount': null,
        'hemoglobinLevel': null,
        'immuneStatus': 'normal',
        'recentInfection': false,
        'bruisingEasy': false,
        'fatigueLevel': 1,
        'symptoms': <String>[],
        'notes': '',
      };

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _logs) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final res = await showParityForm(context, titleKey: existing != null ? 'spleen.edit_log' : 'spleen.add_log', fields: _fields(), initial: {..._defaults(), if (existing != null) ...existing});
    if (res == null) return;
    final entry = {...res, 'id': existing?['id'] ?? newId()};
    if (entry['immuneStatus'] == null) entry['immuneStatus'] = 'normal';
    if (entry['symptoms'] == null) entry['symptoms'] = <String>[];
    if (entry['fatigueLevel'] == null) entry['fatigueLevel'] = 1;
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

  int get _avgPlatelets {
    final vals = _logs.map((e) => e['plateletCount']).whereType<num>().toList();
    if (vals.isEmpty) return 0;
    return (vals.reduce((a, b) => a + b) / vals.length).round();
  }

  List<Object> _status(BuildContext context) {
    if (_logs.isEmpty) return [context.t('spleen.no_data'), context.colors.textMuted];
    final l = _logs.first;
    if (l['immuneStatus'] == 'compromised') return [context.t('spleen.immune_compromised'), context.colors.statusBad];
    if (l['immuneStatus'] == 'weakened') return [context.t('spleen.immune_weakened'), context.colors.statusWarn];
    if ((l['plateletCount'] as num?) != null && (l['plateletCount'] as num) < 150) return [context.t('spleen.low_platelets'), context.colors.statusWarn];
    return [context.t('spleen.good'), context.colors.statusGood];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final status = _status(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'organs.spleen', icon: Icons.shield_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('spleen.add_log'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('spleen.blood_health'), value: status[0] as String, valueColor: status[1] as Color),
          parityStat(context, label: context.t('spleen.avg_platelets'), value: '$_avgPlatelets ${context.t('spleen.k_ul')}'),
          parityStat(context, label: context.t('spleen.immune_status'), value: context.t('spleen.immune.${_logs.isNotEmpty ? (_logs.first['immuneStatus'] ?? 'normal') : 'normal'}')),
          parityStat(context, label: context.t('spleen.total_logs'), value: '${_logs.length}'),
        ]),
        const SizedBox(height: 10),
        Text('${context.t('spleen.normal_range')}: 150-450 ${context.t('spleen.k_ul')}', style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
        const SizedBox(height: 16),
        Text('${context.t('spleen.history')} (${_logs.length} ${context.t('spleen.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_logs.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('spleen.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final l in _logs)
            parityLogRow(
              context,
              title: fmtDateShort(context, (l['date'] ?? '').toString()),
              subtitle: '${context.t('spleen.platelets')}: ${l['plateletCount'] ?? '-'} · ${context.t('spleen.wbc')}: ${l['whiteBloodCellCount'] ?? '-'} · ${context.t('spleen.hemoglobin')}: ${l['hemoglobinLevel'] ?? '-'} · ${context.t('spleen.fatigue_level')}: ${l['fatigueLevel'] ?? 1}${((l['symptoms'] as List?) ?? const []).isNotEmpty ? '\n${(l['symptoms'] as List).join(', ')}' : ''}${(l['notes'] ?? '').toString().isNotEmpty ? '\n${l['notes']}' : ''}',
              onEdit: () => _openForm(edit: l),
              onDelete: () => _delete(l),
            ),
        parityTip(context, 'spleen'),
      ],
    );
  }
}

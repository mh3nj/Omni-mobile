import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_intestines';

class IntestinesTrackerScreen extends StatefulWidget {
  const IntestinesTrackerScreen({super.key});

  @override
  State<IntestinesTrackerScreen> createState() => _IntestinesTrackerScreenState();
}

class _IntestinesTrackerScreenState extends State<IntestinesTrackerScreen> {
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

  List<FieldDef> _fields() => [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        const FieldDef('frequency', FieldKind.integer, labelKey: 'intestines.frequency', hintKey: 'intestines.frequency_placeholder', requiredField: true),
        FieldDef('bristolType', FieldKind.choice, labelKey: 'intestines.bristol_type', options: [
          for (var i = 1; i <= 7; i++) FieldOption('$i', 'intestines.type_$i'),
        ]),
        const FieldDef('pain', FieldKind.toggle, labelKey: 'intestines.pain'),
        const FieldDef('bloating', FieldKind.toggle, labelKey: 'intestines.bloating'),
        const FieldDef('constipation', FieldKind.toggle, labelKey: 'intestines.constipation'),
        const FieldDef('diarrhea', FieldKind.toggle, labelKey: 'intestines.diarrhea'),
        const FieldDef('fiberIntake', FieldKind.integer, labelKey: 'intestines.fiber', hintKey: 'intestines.fiber_placeholder'),
        const FieldDef('waterIntake', FieldKind.integer, labelKey: 'intestines.water', hintKey: 'intestines.water_placeholder'),
        const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  Map<String, dynamic> _defaults() => {
        'date': _date,
        'frequency': 1,
        'bristolType': 4,
        'pain': false,
        'bloating': false,
        'constipation': false,
        'diarrhea': false,
        'fiberIntake': 25,
        'waterIntake': 8,
        'notes': '',
      };

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _logs) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final res = await showParityForm(context, titleKey: existing != null ? 'intestines.edit_log' : 'intestines.add_log', fields: _fields(), initial: {..._defaults(), if (existing != null) ...existing});
    if (res == null) return;
    final entry = {...res, 'id': existing?['id'] ?? newId()};
    entry['bristolType'] = int.tryParse('${entry['bristolType']}') ?? 4;
    entry['frequency'] = entry['frequency'] ?? 1;
    entry['fiberIntake'] = entry['fiberIntake'] ?? 0;
    entry['waterIntake'] = entry['waterIntake'] ?? 0;
    setState(() {
      _logs.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _logs.insert(0, entry);
      _logs.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      _date = entry['date']?.toString() ?? _date;
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'intestines.delete')) return;
    setState(() => _logs.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  int get _avgFiber {
    if (_logs.isEmpty) return 0;
    final sum = _logs.fold<double>(0, (a, l) => a + ((l['fiberIntake'] as num?)?.toDouble() ?? 0));
    return (sum / _logs.length).round();
  }

  double get _idealBmPercent {
    if (_logs.isEmpty) return 0;
    final ideal = _logs.where((l) => (l['bristolType'] as num?)?.toInt() == 4 && l['pain'] != true && l['bloating'] != true).length;
    return ideal * 100 / _logs.length;
  }

  List<Object> _status(BuildContext context) {
    if (_logs.isEmpty) return [context.t('intestines.no_data'), context.colors.textMuted];
    final l = _logs.first;
    final bt = (l['bristolType'] as num?)?.toInt() ?? 4;
    if (bt == 4 && l['pain'] != true && l['bloating'] != true) return [context.t('intestines.excellent'), context.colors.statusGood];
    if (bt == 3 || bt == 5) return [context.t('intestines.good'), context.colors.statusGood];
    if (l['constipation'] == true || l['diarrhea'] == true) return [context.t('intestines.needs_attention'), context.colors.statusWarn];
    return [context.t('intestines.monitor'), context.colors.statusWarn];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final status = _status(context);
    final counts = {for (var i = 1; i <= 7; i++) i: 0};
    for (final l in _logs) {
      final t = (l['bristolType'] as num?)?.toInt() ?? 0;
      if (counts.containsKey(t)) counts[t] = counts[t]! + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'intestines.title', icon: Icons.timeline_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('intestines.add_log'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('intestines.digestive_health'), value: status[0] as String, valueColor: status[1] as Color),
          parityStat(context, label: context.t('intestines.avg_fiber'), value: '$_avgFiber ${context.t('intestines.grams')}'),
          parityStat(context, label: context.t('intestines.ideal_bm_percent'), value: '${_idealBmPercent.round()}%'),
          parityStat(context, label: context.t('intestines.target_fiber'), value: '25-30 ${context.t('intestines.grams')}'),
        ]),
        const SizedBox(height: 16),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('intestines.bristol_chart'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
              const SizedBox(height: 10),
              for (var i = 1; i <= 7; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      SizedBox(width: 62, child: Text('${context.t('intestines.type')} $i', style: TextStyle(fontSize: 11, color: c.textSecondary))),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _logs.isEmpty ? 0 : counts[i]! / _logs.length,
                            minHeight: 8,
                            backgroundColor: c.bgTertiary,
                            color: i == 4 ? c.statusGood : c.brand,
                          ),
                        ),
                      ),
                      SizedBox(width: 26, child: Text('${counts[i]}', textAlign: TextAlign.end, style: TextStyle(fontSize: 11, color: c.textTertiary))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('${context.t('intestines.history')} (${_logs.length} ${context.t('intestines.movements')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_logs.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('intestines.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final l in _logs)
            parityLogRow(
              context,
              title: '${fmtDateShort(context, (l['date'] ?? '').toString())} · ${context.t('intestines.type')} ${l['bristolType'] ?? '-'}',
              subtitle: '${context.t('intestines.frequency')}: ${l['frequency'] ?? 0} · ${context.t('intestines.fiber')}: ${l['fiberIntake'] ?? 0}${context.t('intestines.grams')} · ${context.t('intestines.water')}: ${l['waterIntake'] ?? 0}${(l['notes'] ?? '').toString().isNotEmpty ? '\n${l['notes']}' : ''}',
              onEdit: () => _openForm(edit: l),
              onDelete: () => _delete(l),
            ),
        parityTip(context, 'intestines'),
      ],
    );
  }
}

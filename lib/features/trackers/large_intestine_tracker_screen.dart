import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_large_intestine';

class LargeIntestineTrackerScreen extends StatefulWidget {
  const LargeIntestineTrackerScreen({super.key});

  @override
  State<LargeIntestineTrackerScreen> createState() => _LargeIntestineTrackerScreenState();
}

class _LargeIntestineTrackerScreenState extends State<LargeIntestineTrackerScreen> {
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
        const FieldDef('bowelMovements', FieldKind.integer, labelKey: 'large_intestine.bowel_movements', hintKey: 'large_intestine.bowel_movements_placeholder'),
        const FieldDef('fiberIntake', FieldKind.integer, labelKey: 'large_intestine.fiber_intake', hintKey: 'large_intestine.fiber_placeholder'),
        const FieldDef('waterIntake', FieldKind.integer, labelKey: 'large_intestine.water_intake', hintKey: 'large_intestine.water_placeholder'),
        const FieldDef('symptoms', FieldKind.multiChoice, labelKey: 'large_intestine.symptoms_title', storeLabel: true, options: [
          FieldOption('bloating', 'large_intestine.symptoms.bloating'),
          FieldOption('diarrhea', 'large_intestine.symptoms.diarrhea'),
        ]),
        const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  Map<String, dynamic> _defaults() => {
        'date': _date,
        'bowelMovements': 1,
        'fiberIntake': 25,
        'waterIntake': 8,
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
    final res = await showParityForm(context, titleKey: existing != null ? 'common.edit' : 'large_intestine.add_log', fields: _fields(), initial: {..._defaults(), if (existing != null) ...existing});
    if (res == null) return;
    final entry = {...res, 'id': existing?['id'] ?? newId()};
    entry['bowelMovements'] = entry['bowelMovements'] ?? 0;
    entry['fiberIntake'] = entry['fiberIntake'] ?? 0;
    entry['waterIntake'] = entry['waterIntake'] ?? 0;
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
    if (!await confirmDelete(context, 'large_intestine.delete')) return;
    setState(() => _logs.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  double get _avgBm {
    if (_logs.isEmpty) return 0;
    final sum = _logs.fold<double>(0, (a, l) => a + ((l['bowelMovements'] as num?)?.toDouble() ?? 0));
    return sum / _logs.length;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final today = _logs.where((e) => e['date'] == _date).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'large_intestine.title', icon: Icons.donut_large_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('large_intestine.add_log'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('large_intestine.avg_bowel_movements'), value: _avgBm.toStringAsFixed(1)),
          parityStat(context, label: context.t('large_intestine.bowel_movements'), value: today == null ? '—' : '${today['bowelMovements']}'),
          parityStat(context, label: context.t('large_intestine.fiber_intake'), value: today == null ? '—' : '${today['fiberIntake']}${context.t('common.grams')}'),
          parityStat(context, label: context.t('large_intestine.total_logs'), value: '${_logs.length}'),
        ]),
        const SizedBox(height: 16),
        Text('${context.t('large_intestine.history')} (${_logs.length} ${context.t('large_intestine.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_logs.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('large_intestine.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final l in _logs)
            parityLogRow(
              context,
              title: fmtDateShort(context, (l['date'] ?? '').toString()),
              subtitle: '${context.t('large_intestine.bowel_movements')}: ${l['bowelMovements'] ?? 0} · ${context.t('large_intestine.fiber_intake')}: ${l['fiberIntake'] ?? 0}${context.t('common.grams')} · ${context.t('large_intestine.water_intake')}: ${l['waterIntake'] ?? 0}${((l['symptoms'] as List?) ?? const []).isNotEmpty ? '\n${(l['symptoms'] as List).join(', ')}' : ''}${(l['notes'] ?? '').toString().isNotEmpty ? '\n${l['notes']}' : ''}',
              onEdit: () => _openForm(edit: l),
              onDelete: () => _delete(l),
            ),
        parityTip(context, 'large_intestine'),
      ],
    );
  }
}

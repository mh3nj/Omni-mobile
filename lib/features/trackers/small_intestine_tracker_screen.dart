import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_small_intestine';

class SmallIntestineTrackerScreen extends StatefulWidget {
  const SmallIntestineTrackerScreen({super.key});

  @override
  State<SmallIntestineTrackerScreen> createState() => _SmallIntestineTrackerScreenState();
}

class _SmallIntestineTrackerScreenState extends State<SmallIntestineTrackerScreen> {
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
    return [
      const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
      const FieldDef('nutrientAbsorption', FieldKind.choice, labelKey: 'small_intestine.nutrient_absorption', options: [
        FieldOption('good', 'small_intestine.absorption.good'),
        FieldOption('fair', 'small_intestine.absorption.fair'),
        FieldOption('poor', 'small_intestine.absorption.poor'),
      ]),
      const FieldDef('digestiveComfort', FieldKind.slider, labelKey: 'small_intestine.digestive_comfort', min: 1, max: 10, divisions: 9),
      FieldDef('foodIntolerances', FieldKind.multiChoice, labelKey: 'small_intestine.intolerances_title', storeLabel: true, options: prefixOptions('small_intestine.intolerances', ['gluten', 'lactose', 'fodmap', 'nuts', 'soy', 'eggs', 'shellfish', 'corn'])),
      FieldDef('symptoms', FieldKind.multiChoice, labelKey: 'small_intestine.symptoms_title', storeLabel: true, options: prefixOptions('small_intestine.symptoms', ['bloating', 'diarrhea', 'bone_pain', 'brain_fog', 'fatigue', 'skin_rash', 'stomach_pain', 'weight_loss', 'anemia', 'cramping'])),
      const FieldDef('mealsPerDay', FieldKind.integer, labelKey: 'small_intestine.meals_per_day', hintKey: 'small_intestine.meals_placeholder'),
      const FieldDef('supplementIntake', FieldKind.toggle, labelKey: 'small_intestine.supplement_intake'),
      const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
    ];
  }

  Map<String, dynamic> _defaults() => {
        'date': _date,
        'nutrientAbsorption': 'good',
        'digestiveComfort': 5,
        'foodIntolerances': <String>[],
        'symptoms': <String>[],
        'mealsPerDay': 3,
        'supplementIntake': false,
        'notes': '',
      };

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _logs) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final res = await showParityForm(context, titleKey: existing != null ? 'common.edit' : 'small_intestine.add_log', fields: _fields(), initial: {..._defaults(), if (existing != null) ...existing});
    if (res == null) return;
    final entry = {...res, 'id': existing?['id'] ?? newId()};
    if (entry['nutrientAbsorption'] == null) entry['nutrientAbsorption'] = 'good';
    if (entry['digestiveComfort'] == null) entry['digestiveComfort'] = 5;
    if (entry['foodIntolerances'] == null) entry['foodIntolerances'] = <String>[];
    if (entry['symptoms'] == null) entry['symptoms'] = <String>[];
    if (entry['mealsPerDay'] == null) entry['mealsPerDay'] = 0;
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

  double get _avgComfort {
    if (_logs.isEmpty) return 0;
    final sum = _logs.fold<double>(0, (a, l) => a + ((l['digestiveComfort'] as num?)?.toDouble() ?? 0));
    return sum / _logs.length;
  }

  Set<String> get _activeIntolerances => {
        for (final l in _logs)
          for (final i in ((l['foodIntolerances'] as List?) ?? const [])) i.toString(),
      };

  List<Object> _status(BuildContext context) {
    if (_logs.isEmpty) return [context.t('small_intestine.no_data'), context.colors.textMuted];
    final a = _logs.first['nutrientAbsorption'];
    if (a == 'poor') return [context.t('small_intestine.poor_absorption'), context.colors.statusBad];
    if (a == 'fair') return [context.t('small_intestine.fair_absorption'), context.colors.statusWarn];
    return [context.t('small_intestine.good_absorption'), context.colors.statusGood];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final status = _status(context);
    final intolerances = _activeIntolerances;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'small_intestine.title', icon: Icons.biotech_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('small_intestine.add_log'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('small_intestine.nutrient_absorption'), value: status[0] as String, valueColor: status[1] as Color),
          parityStat(context, label: context.t('small_intestine.avg_comfort'), value: _avgComfort.toStringAsFixed(1)),
          parityStat(context, label: context.t('small_intestine.active_intolerances'), value: '${intolerances.length}'),
          parityStat(context, label: context.t('small_intestine.total_logs'), value: '${_logs.length}'),
        ]),
        if (intolerances.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 6, runSpacing: 6, children: [for (final i in intolerances) Chip(label: Text(i), visualDensity: VisualDensity.compact)]),
          ),
        const SizedBox(height: 16),
        Text('${context.t('small_intestine.history')} (${_logs.length} ${context.t('small_intestine.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_logs.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('small_intestine.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final l in _logs)
            parityLogRow(
              context,
              title: fmtDateShort(context, (l['date'] ?? '').toString()),
              subtitle: '${context.t('small_intestine.title')}: ${context.t('small_intestine.absorption.${l['nutrientAbsorption'] ?? 'good'}')} · ${context.t('small_intestine.digestive_comfort')}: ${l['digestiveComfort'] ?? 5}/10 · ${context.t('small_intestine.supplements')}: ${l['supplementIntake'] == true ? context.t('small_intestine.yes') : context.t('small_intestine.no')}${((l['foodIntolerances'] as List?) ?? const []).isNotEmpty ? '\n${(l['foodIntolerances'] as List).join(', ')}' : ''}${((l['symptoms'] as List?) ?? const []).isNotEmpty ? '\n${(l['symptoms'] as List).join(', ')}' : ''}${(l['notes'] ?? '').toString().isNotEmpty ? '\n${l['notes']}' : ''}',
              onEdit: () => _openForm(edit: l),
              onDelete: () => _delete(l),
            ),
        parityTip(context, 'small_intestine'),
      ],
    );
  }
}

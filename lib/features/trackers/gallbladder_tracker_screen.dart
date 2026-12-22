import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_gallbladder';

class GallbladderTrackerScreen extends StatefulWidget {
  const GallbladderTrackerScreen({super.key});

  @override
  State<GallbladderTrackerScreen> createState() => _GallbladderTrackerScreenState();
}

class _GallbladderTrackerScreenState extends State<GallbladderTrackerScreen> {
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
    final sym = ['abdominal_pain', 'nausea', 'vomiting', 'bloating', 'indigestion', 'fever', 'jaundice', 'dark_urine', 'pale_stool', 'chills'];
    return [
      const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
      const FieldDef('gallstonePain', FieldKind.toggle, labelKey: 'gallbladder.gallstone_pain_today'),
      const FieldDef('painLevel', FieldKind.slider, labelKey: 'gallbladder.pain_level', min: 0, max: 10, divisions: 10, visibleWhen: _hasPain),
      const FieldDef('painLocation', FieldKind.text, labelKey: 'gallbladder.pain_location', hintKey: 'gallbladder.pain_location_placeholder', visibleWhen: _hasPain),
      const FieldDef('fattyFoodIntake', FieldKind.choice, labelKey: 'gallbladder.fatty_food_intake', options: [
        FieldOption('none', 'gallbladder.fat.none'),
        FieldOption('low', 'gallbladder.fat.low'),
        FieldOption('moderate', 'gallbladder.fat.moderate'),
        FieldOption('high', 'gallbladder.fat.high'),
      ]),
      const FieldDef('nauseaAfterEating', FieldKind.toggle, labelKey: 'gallbladder.nausea_after_eating'),
      const FieldDef('bileProduction', FieldKind.choice, labelKey: 'gallbladder.bile_status', options: [
        FieldOption('normal', 'gallbladder.bile.normal'),
        FieldOption('reduced', 'gallbladder.bile.reduced'),
        FieldOption('excess', 'gallbladder.bile.excess'),
      ]),
      FieldDef('symptoms', FieldKind.multiChoice, labelKey: 'gallbladder.symptoms_title', storeLabel: true, options: prefixOptions('gallbladder.symptoms', sym)),
      const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
    ];
  }

  static bool _hasPain(Map<String, dynamic> v) => v['gallstonePain'] == true;

  Map<String, dynamic> _defaults() => {
        'date': _date,
        'fattyFoodIntake': 'none',
        'gallstonePain': false,
        'painLevel': 0,
        'painLocation': '',
        'nauseaAfterEating': false,
        'bileProduction': 'normal',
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
    final res = await showParityForm(context, titleKey: existing != null ? 'gallbladder.edit_log' : 'gallbladder.add_log', fields: _fields(), initial: {..._defaults(), if (existing != null) ...existing});
    if (res == null) return;
    final entry = {...res, 'id': existing?['id'] ?? newId()};
    if (entry['bileProduction'] == null) entry['bileProduction'] = 'normal';
    if (entry['fattyFoodIntake'] == null) entry['fattyFoodIntake'] = 'none';
    if (entry['symptoms'] == null) entry['symptoms'] = <String>[];
    if (entry['gallstonePain'] != true) {
      entry['painLevel'] = entry['painLevel'] ?? 0;
      entry['painLocation'] = '';
    }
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
      if (l['gallstonePain'] != true) {
        s++;
      } else {
        break;
      }
    }
    return s;
  }

  List<Object> _status(BuildContext context) {
    if (_logs.isEmpty) return [context.t('gallbladder.no_data'), context.colors.textMuted];
    final l = _logs.first;
    final pain = l['gallstonePain'] == true;
    final level = (l['painLevel'] as num?)?.toInt() ?? 0;
    if (pain && level >= 4) return [context.t('gallbladder.severe_pain'), context.colors.statusBad];
    if (pain) return [context.t('gallbladder.pain_present'), context.colors.statusWarn];
    if (l['fattyFoodIntake'] == 'high') return [context.t('gallbladder.high_fat_diet'), context.colors.statusWarn];
    return [context.t('gallbladder.good'), context.colors.statusGood];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final status = _status(context);
    final today = _logs.where((e) => e['date'] == _date).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'organs.gallbladder', icon: Icons.water_drop_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('gallbladder.add_log'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('gallbladder.gallbladder_health'), value: status[0] as String, valueColor: status[1] as Color),
          parityStat(context, label: context.t('gallbladder.pain_free_streak'), value: '$_streak ${context.t('common.days')}'),
          parityStat(context, label: context.t('gallbladder.bile_status'), value: context.t('gallbladder.bile.${today?['bileProduction'] ?? 'normal'}')),
          parityStat(context, label: context.t('gallbladder.total_logs'), value: '${_logs.length}'),
        ]),
        const SizedBox(height: 10),
        Text('${context.t('gallbladder.gallstone_pain')}: ${today?['gallstonePain'] == true ? context.t('gallbladder.yes') : context.t('gallbladder.no')} · ${context.t('gallbladder.pain_level')}: ${today?['painLevel'] ?? 0}', style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
        const SizedBox(height: 16),
        Text('${context.t('gallbladder.history')} (${_logs.length} ${context.t('gallbladder.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_logs.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('gallbladder.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final l in _logs)
            parityLogRow(
              context,
              title: fmtDateShort(context, (l['date'] ?? '').toString()),
              subtitle: '${context.t('gallbladder.pain_level')}: ${l['painLevel'] ?? 0}${(l['painLocation'] ?? '').toString().isNotEmpty ? ' (${l['painLocation']})' : ''} · ${context.t('gallbladder.fatty_food_intake')}: ${context.t('gallbladder.fat.${l['fattyFoodIntake'] ?? 'none'}')} · ${context.t('gallbladder.bile_status')}: ${context.t('gallbladder.bile.${l['bileProduction'] ?? 'normal'}')}${((l['symptoms'] as List?) ?? const []).isNotEmpty ? '\n${(l['symptoms'] as List).join(', ')}' : ''}${(l['notes'] ?? '').toString().isNotEmpty ? '\n${l['notes']}' : ''}',
              onEdit: () => _openForm(edit: l),
              onDelete: () => _delete(l),
            ),
        parityTip(context, 'gallbladder'),
      ],
    );
  }
}

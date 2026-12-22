import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_activity';

class ActivityTrackerScreen extends StatefulWidget {
  const ActivityTrackerScreen({super.key});

  @override
  State<ActivityTrackerScreen> createState() => _ActivityTrackerScreenState();
}

class _ActivityTrackerScreenState extends State<ActivityTrackerScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _loaded = false;
  String _view = 'list';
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
    if (mounted) setState(() { _entries = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _entries);

  static const _types = ['walking', 'running', 'gym', 'cycling', 'swimming', 'yoga', 'other'];
  static const _calMult = {
    'walking': [3, 4, 5],
    'running': [9, 11, 13],
    'gym': [4, 6, 8],
    'cycling': [5, 8, 10],
    'swimming': [6, 8, 10],
    'yoga': [2, 3, 4],
    'other': [4, 5, 6],
  };

  int _autoCalories(String type, int duration, String intensity) {
    final arr = _calMult[type] ?? const [4, 5, 6];
    final mult = intensity == 'low' ? arr[0] : (intensity == 'high' ? arr[2] : arr[1]);
    return duration * mult;
  }

  List<FieldDef> _fields() => [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('type', FieldKind.choice, labelKey: 'activity.type', options: [for (final t in _types) FieldOption(t, 'activity.$t')]),
        const FieldDef('duration', FieldKind.integer, labelKey: 'activity.duration', requiredField: true),
        const FieldDef('intensity', FieldKind.choice, labelKey: 'activity.intensity', options: [
          FieldOption('low', 'activity.light'),
          FieldOption('medium', 'activity.moderate'),
          FieldOption('high', 'activity.intense'),
        ]),
        const FieldDef('calories', FieldKind.integer, labelKey: 'activity.calories', hintKey: 'common.auto'),
        const FieldDef('steps', FieldKind.integer, labelKey: 'activity.steps'),
        const FieldDef('distance', FieldKind.decimal, labelKey: 'activity.distance'),
        const FieldDef('heartRate', FieldKind.integer, labelKey: 'activity.heart_rate'),
        const FieldDef('bloodSugarBefore', FieldKind.integer, labelKey: 'activity.blood_sugar_before'),
        const FieldDef('bloodSugarAfter', FieldKind.integer, labelKey: 'activity.blood_sugar_after'),
        const FieldDef('notes', FieldKind.text, labelKey: 'activity.notes'),
      ];

  Map<String, dynamic> _defaults() => {
        'date': _date,
        'type': 'walking',
        'intensity': 'medium',
        'duration': null,
        'calories': null,
        'steps': null,
        'distance': null,
        'heartRate': null,
        'bloodSugarBefore': null,
        'bloodSugarAfter': null,
        'notes': '',
      };

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(context, titleKey: edit != null ? 'activity.edit' : 'activity.add', fields: _fields(), initial: {..._defaults(), if (edit != null) ...edit}, saveKey: 'activity.save');
    if (res == null) return;
    final duration = res['duration'] as int?;
    if (duration == null) return;
    final type = res['type'].toString();
    final intensity = res['intensity'].toString();
    final calories = res['calories'] as int? ?? _autoCalories(type, duration, intensity);
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      'type': type,
      'duration': duration,
      'intensity': intensity,
      'calories': calories,
      if (res['steps'] != null) 'steps': res['steps'],
      if (res['distance'] != null) 'distance': res['distance'],
      if (res['heartRate'] != null) 'heartRate': res['heartRate'],
      if (res['bloodSugarBefore'] != null) 'bloodSugarBefore': res['bloodSugarBefore'],
      if (res['bloodSugarAfter'] != null) 'bloodSugarAfter': res['bloodSugarAfter'],
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      if (edit != null) {
        final i = _entries.indexWhere((e) => e['id'] == edit['id']);
        if (i >= 0) _entries[i] = entry;
      } else {
        _entries.insert(0, entry);
      }
      _entries.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'activity.delete_confirm')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  int _n(dynamic v) => (v as num?)?.round() ?? 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final totalDuration = _entries.fold<int>(0, (a, e) => a + _n(e['duration']));
    final totalCalories = _entries.fold<int>(0, (a, e) => a + _n(e['calories']));
    final avgDuration = _entries.isEmpty ? 0 : (totalDuration / _entries.length).round();
    final days = [for (var i = 6; i >= 0; i--) ymd(DateTime.now().subtract(Duration(days: i)))];
    final weekly = {for (final d in days) d: _entries.where((e) => e['date'] == d).fold<int>(0, (a, e) => a + _n(e['duration']))};
    final maxWeekly = weekly.values.fold<int>(0, (a, b) => a > b ? a : b).clamp(30, 1 << 30);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'activity.title', icon: Icons.directions_run_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('activity.add'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('activity.total_activities'), value: '${_entries.length}'),
          parityStat(context, label: context.t('activity.total_duration'), value: '$totalDuration ${context.t('activity.minutes_abbr')}'),
          parityStat(context, label: context.t('activity.total_calories'), value: '$totalCalories ${context.t('activity.calories_abbr')}'),
          parityStat(context, label: context.t('activity.avg_duration'), value: '$avgDuration ${context.t('activity.minutes_abbr')}'),
        ]),
        const SizedBox(height: 14),
        Row(
          children: [
            ChoiceChip(label: Text(context.t('activity.list_view')), selected: _view == 'list', onSelected: (_) => setState(() => _view = 'list')),
            const SizedBox(width: 8),
            ChoiceChip(label: Text(context.t('activity.weekly')), selected: _view == 'chart', onSelected: (_) => setState(() => _view = 'chart')),
          ],
        ),
        const SizedBox(height: 10),
        if (_view == 'chart')
          OmniCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t('activity.weekly'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final d in days)
                      Expanded(
                        child: Column(
                          children: [
                            Text('${weekly[d]}', style: TextStyle(fontSize: 9.5, color: c.textTertiary)),
                            const SizedBox(height: 4),
                            Container(
                              height: 60 * ((weekly[d] ?? 0) / maxWeekly).clamp(0.04, 1.0),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(color: c.brand.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(5)),
                            ),
                            const SizedBox(height: 4),
                            Text(d.substring(8, 10), style: TextStyle(fontSize: 10, color: c.textTertiary)),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          )
        else if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('activity.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${context.t('activity.history')} (${_entries.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
              const SizedBox(height: 8),
              for (final e in _entries)
                parityLogRow(
                  context,
                  title: '${context.t('activity.${e['type'] ?? 'other'}')} · ${_n(e['duration'])} ${context.t('activity.minutes_abbr')} · ${context.t('activity.${e['intensity'] == 'low' ? 'light' : (e['intensity'] == 'high' ? 'intense' : 'moderate')}')}',
                  subtitle: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${_n(e['calories'])} ${context.t('activity.calories_abbr')}${e['steps'] != null ? ' · ${e['steps']} ${context.t('activity.steps_label')}' : ''}${e['distance'] != null ? ' · ${e['distance']} ${context.t('activity.km')}' : ''}${e['heartRate'] != null ? ' · ${e['heartRate']} ${context.t('activity.heart_rate_abbr')}' : ''}${e['bloodSugarBefore'] != null || e['bloodSugarAfter'] != null ? '\n${context.t('activity.blood_sugar_before')}: ${e['bloodSugarBefore'] ?? '-'} · ${context.t('activity.blood_sugar_after')}: ${e['bloodSugarAfter'] ?? '-'}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                  onEdit: () => _openForm(edit: e),
                  onDelete: () => _delete(e),
                ),
            ],
          ),
        parityTip(context, 'activity'),
      ],
    );
  }
}

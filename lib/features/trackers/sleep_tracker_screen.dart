import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_sleep';

class SleepTrackerScreen extends StatefulWidget {
  const SleepTrackerScreen({super.key});

  @override
  State<SleepTrackerScreen> createState() => _SleepTrackerScreenState();
}

class _SleepTrackerScreenState extends State<SleepTrackerScreen> {
  List<Map<String, dynamic>> _entries = [];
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
    if (mounted) setState(() { _entries = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _entries);

  double _calcDuration(String bed, String wake) {
    final b = bed.split(':');
    final w = wake.split(':');
    final bh = int.tryParse(b.isNotEmpty ? b[0] : '') ?? 0;
    final bm = int.tryParse(b.length > 1 ? b[1] : '') ?? 0;
    final wh = int.tryParse(w.isNotEmpty ? w[0] : '') ?? 0;
    final wm = int.tryParse(w.length > 1 ? w[1] : '') ?? 0;
    var mins = wh * 60 + wm - (bh * 60 + bm);
    if (mins < 0) mins += 24 * 60;
    return (mins / 60 * 10).round() / 10;
  }

  List<FieldDef> _fields() => [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        const FieldDef('bedtime', FieldKind.time, labelKey: 'sleep.bedtime'),
        const FieldDef('wakeTime', FieldKind.time, labelKey: 'sleep.waketime'),
        const FieldDef('quality', FieldKind.slider, labelKey: 'sleep.quality', min: 1, max: 5, divisions: 4),
        const FieldDef('deepSleep', FieldKind.integer, labelKey: 'sleep.deep_sleep'),
        const FieldDef('wakeups', FieldKind.integer, labelKey: 'sleep.wakeups'),
        const FieldDef('notes', FieldKind.text, labelKey: 'sleep.notes'),
      ];

  Map<String, dynamic> _defaults() => {
        'date': _date,
        'bedtime': '23:00',
        'wakeTime': '07:00',
        'quality': 3,
        'deepSleep': null,
        'wakeups': null,
        'notes': '',
      };

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _entries) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final initial = {..._defaults(), if (existing != null) ...existing};
    final res = await showParityForm(context, titleKey: existing != null ? 'sleep.edit' : 'sleep.add', fields: _fields(), initial: initial, saveKey: 'sleep.save');
    if (res == null) return;
    final bed = res['bedtime']?.toString() ?? '23:00';
    final wake = res['wakeTime']?.toString() ?? '07:00';
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      'bedtime': bed,
      'wakeTime': wake,
      'duration': (res['bedtime'] == null && res['wakeTime'] == null && existing != null && existing['duration'] != null) ? existing['duration'] : _calcDuration(bed, wake),
      'quality': res['quality'] ?? 3,
      if (res['deepSleep'] != null) 'deepSleep': res['deepSleep'],
      if (res['wakeups'] != null) 'wakeups': res['wakeups'],
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
      if (existing?['snoringRecording'] != null) 'snoringRecording': existing!['snoringRecording'],
    };
    setState(() {
      _entries.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _entries.insert(0, entry);
      _entries.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      _date = entry['date'].toString();
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final avgDuration = _entries.isEmpty ? 0.0 : _entries.fold<double>(0, (a, e) => a + _d(e['duration'])) / _entries.length;
    final avgQuality = _entries.isEmpty ? 0.0 : _entries.fold<double>(0, (a, e) => a + _d(e['quality'])) / _entries.length;
    final totalHours = _entries.fold<double>(0, (a, e) => a + _d(e['duration']));
    final days = [for (var i = 6; i >= 0; i--) ymd(DateTime.now().subtract(Duration(days: i)))];
    final weekly = {for (final d in days) d: _entries.where((e) => e['date'] == d).fold<double>(0, (a, e) => a + _d(e['duration']))};
    final maxWeekly = weekly.values.fold<double>(0, (a, b) => a > b ? a : b).clamp(8, 1 << 30);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'sleep.title', icon: Icons.bedtime_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('sleep.add'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('sleep.avg_sleep'), value: '${avgDuration.toStringAsFixed(1)} ${context.t('common.hours')}'),
          parityStat(context, label: context.t('sleep.avg_quality'), value: '${avgQuality.toStringAsFixed(1)} / 5'),
          parityStat(context, label: context.t('sleep.total_sleep'), value: '${totalHours.toStringAsFixed(1)} ${context.t('common.hours')}'),
          parityStat(context, label: context.t('sleep.target'), value: '7-9 ${context.t('common.hours')}'),
        ]),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('sleep.weekly'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final d in days)
                    Expanded(
                      child: Column(
                        children: [
                          Text('${(weekly[d] ?? 0) > 0 ? (weekly[d] ?? 0).toStringAsFixed(1) : ''}', style: TextStyle(fontSize: 9.5, color: c.textTertiary)),
                          const SizedBox(height: 4),
                          Container(
                            height: 56 * (((weekly[d] ?? 0) / maxWeekly).clamp(0.04, 1.0)),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(color: c.brand.withValues(alpha: d == todayYmd() ? 1 : 0.45), borderRadius: BorderRadius.circular(5)),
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
        ),
        const SizedBox(height: 14),
        Text('${context.t('sleep.history')} (${_entries.length} ${context.t('status.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('common.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            parityLogRow(
              context,
              title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${_d(e['duration']).toStringAsFixed(1)} ${context.t('common.hours_abbr')} · ${e['quality'] ?? '-'}/5',
              subtitle: '${context.t('sleep.bedtime')} ${e['bedtime'] ?? '--:--'} → ${context.t('sleep.waketime')} ${e['wakeTime'] ?? '--:--'}${e['deepSleep'] != null ? ' · ${context.t('sleep.deep_sleep')}: ${e['deepSleep']}' : ''}${e['wakeups'] != null ? ' · ${context.t('sleep.wakeups')}: ${e['wakeups']}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
              onEdit: () => _openForm(edit: e),
              onDelete: () => _delete(e),
            ),
        parityTip(context, 'sleep'),
      ],
    );
  }
}

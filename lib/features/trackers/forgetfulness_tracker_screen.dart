import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_forgetfulness';

class ForgetfulnessTrackerScreen extends StatefulWidget {
  const ForgetfulnessTrackerScreen({super.key});

  @override
  State<ForgetfulnessTrackerScreen> createState() => _ForgetfulnessTrackerScreenState();
}

class _ForgetfulnessTrackerScreenState extends State<ForgetfulnessTrackerScreen> {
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

  List<FieldDef> _fields() => const [
        FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('incidents', FieldKind.integer, labelKey: 'forgetfulness.memory_lapses', hintKey: 'forgetfulness.incidents_placeholder', requiredField: true),
        FieldDef('description', FieldKind.text, labelKey: 'forgetfulness.what_forgotten'),
        FieldDef('context', FieldKind.text, labelKey: 'forgetfulness.context', hintKey: 'forgetfulness.context_placeholder'),
      ];

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _entries) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final res = await showParityForm(
      context,
      titleKey: existing != null ? 'common.edit' : 'forgetfulness.log_today',
      fields: _fields(),
      initial: {'date': _date, 'incidents': 0, if (existing != null) ...existing},
      saveKey: 'common.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      'incidents': res['incidents'] ?? 0,
      if ((res['description'] ?? '').toString().isNotEmpty) 'description': res['description'],
      if ((res['context'] ?? '').toString().isNotEmpty) 'context': res['context'],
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

  double _avgRange(DateTime from, DateTime to) {
    final items = _entries.where((e) {
      final d = DateTime.tryParse((e['date'] ?? '').toString());
      return d != null && !d.isBefore(from) && !d.isAfter(to);
    }).toList();
    if (items.isEmpty) return 0;
    return items.fold<double>(0, (a, e) => a + ((e['incidents'] as num?)?.toDouble() ?? 0)) / items.length;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final now = DateTime.now();
    final total = _entries.fold<int>(0, (a, e) => a + ((e['incidents'] as num?)?.toInt() ?? 0));
    final weekAvg = _avgRange(now.subtract(const Duration(days: 6)), now);
    final prevAvg = _avgRange(now.subtract(const Duration(days: 13)), now.subtract(const Duration(days: 7)));
    final trend = _entries.isEmpty
        ? '—'
        : (weekAvg < prevAvg ? context.t('forgetfulness.improving') : (weekAvg > prevAvg ? context.t('forgetfulness.worsening') : context.t('forgetfulness.stable')));
    final trendColor = weekAvg < prevAvg ? c.statusGood : (weekAvg > prevAvg ? c.statusBad : c.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'forgetfulness.title', icon: Icons.psychology_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('forgetfulness.total_incidents'), value: '$total'),
          parityStat(context, label: context.t('forgetfulness.weekly_avg'), value: weekAvg.toStringAsFixed(1)),
          parityStat(context, label: context.t('forgetfulness.days_tracked'), value: '${_entries.length}'),
          parityStat(context, label: context.t('forgetfulness.trend'), value: trend, valueColor: trendColor),
        ]),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('forgetfulness.log_today'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        Text('${context.t('forgetfulness.history')} (${_entries.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('forgetfulness.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            parityLogRow(
              context,
              title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${e['incidents'] ?? 0} ${context.t('forgetfulness.memory_lapses')}',
              subtitle: '${(e['description'] ?? '').toString().isNotEmpty ? '${context.t('forgetfulness.what_forgotten')}: ${e['description']}' : ''}${(e['context'] ?? '').toString().isNotEmpty ? ' · ${context.t('forgetfulness.context')}: ${e['context']}' : ''}',
              onEdit: () => _openForm(edit: e),
              onDelete: () => _delete(e),
            ),
        parityTip(context, 'forgetfulness'),
      ],
    );
  }
}

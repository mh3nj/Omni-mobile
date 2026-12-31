import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/omni_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_caffeine';

class CaffeineTrackerScreen extends StatefulWidget {
  const CaffeineTrackerScreen({super.key});

  @override
  State<CaffeineTrackerScreen> createState() => _CaffeineTrackerScreenState();
}

class _CaffeineTrackerScreenState extends State<CaffeineTrackerScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _loaded = false;

  static const _sources = ['coffee', 'espresso', 'black_tea', 'green_tea', 'soda', 'energy_drink', 'dark_chocolate', 'matcha'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    raw.sort((a, b) =>
        (OmniData.entryTime(b)?.millisecondsSinceEpoch ?? 0)
            .compareTo(OmniData.entryTime(a)?.millisecondsSinceEpoch ?? 0));
    if (mounted) setState(() { _entries = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _entries);

  List<FieldDef> _fields() => [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('source', FieldKind.choice, labelKey: 'caffeine.source', options: [for (final s in _sources) FieldOption(s, 'caffeine.$s')]),
        const FieldDef('mg', FieldKind.integer, labelKey: 'caffeine.amount_mg', hintKey: 'caffeine.custom_mg_placeholder', requiredField: true),
        const FieldDef('time', FieldKind.time, labelKey: 'caffeine.time'),
        const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(
      context,
      titleKey: edit != null ? 'common.edit' : 'caffeine.log_intake',
      fields: _fields(),
      initial: {
        'date': edit == null ? todayYmd() : OmniData.entryDate(edit),
        'source': 'coffee',
        'time': edit == null ? hhmm(DateTime.now()) : fmtEntryTime(edit),
        if (edit != null) ...edit,
        if (edit != null) 'date': OmniData.entryDate(edit),
        if (edit != null) 'time': fmtEntryTime(edit),
      },
      saveKey: 'common.save',
    );
    if (res == null || res['mg'] == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'source': res['source'] ?? 'coffee',
      'mg': res['mg'],
      'amount': res['mg'],
      'time': res['time'] ?? hhmm(DateTime.now()),
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      if (edit != null) {
        final i = _entries.indexWhere((e) => e['id'] == edit['id']);
        if (i >= 0) _entries[i] = entry; else _entries.insert(0, entry);
      } else {
        _entries.insert(0, entry);
      }
      _entries.sort((a, b) =>
          (OmniData.entryTime(b)?.millisecondsSinceEpoch ?? 0)
              .compareTo(OmniData.entryTime(a)?.millisecondsSinceEpoch ?? 0));
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final today = todayYmd();
    final todayTotal = _entries.where((e) => OmniData.entryDate(e) == today).fold<int>(0, (a, e) => a + OmniData.caffeineMg(e).round());
    const limit = 400;
    final exceeds = todayTotal > limit;
    final days = [for (var i = 6; i >= 0; i--) ymd(DateTime.now().subtract(Duration(days: i)))];
    final weekly = {for (final d in days) d: _entries.where((e) => OmniData.entryDate(e) == d).fold<int>(0, (a, e) => a + OmniData.caffeineMg(e).round())};
    final maxWeekly = weekly.values.fold<int>(0, (a, b) => a > b ? a : b).clamp(100, 1 << 30);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'caffeine.title', icon: Icons.coffee_outlined),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('caffeine.log_intake')))),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('caffeine.today_caffeine'), value: '$todayTotal ${context.t('caffeine.amount_mg').replaceAll('(mg)', '').trim()}', valueColor: exceeds ? c.statusBad : c.textPrimary),
          parityStat(context, label: context.t('caffeine.recommended_limit'), value: '$limit mg'),
          parityStat(context, label: context.t('common.total'), value: '${_entries.length}'),
          parityStat(context, label: context.t('caffeine.time'), value: _entries.isEmpty ? '—' : fmtEntryTime(_entries.first)),
        ]),
        if (exceeds)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.statusBad.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Text('⚠ ${context.t('caffeine.exceeds_limit')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.statusBad)),
            ),
          ),
        const SizedBox(height: 14),
        OmniCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('caffeine.weekly'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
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
                            height: 56 * (((weekly[d] ?? 0) / maxWeekly).clamp(0.04, 1.0)),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(color: (weekly[d] ?? 0) > limit ? c.statusBad : c.brand.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(5)),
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
        Text('${context.t('caffeine.history')} (${_entries.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('caffeine.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            parityLogRow(
              context,
              title: '${context.t('caffeine.${e['source'] ?? 'coffee'}')} · ${OmniData.caffeineMg(e).round()} mg',
              subtitle: '${fmtEntryDate(context, e)} · ${fmtEntryTime(e)}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
              onEdit: () => _openForm(edit: e),
              onDelete: () => _delete(e),
            ),
        parityTip(context, 'caffeine'),
      ],
    );
  }
}

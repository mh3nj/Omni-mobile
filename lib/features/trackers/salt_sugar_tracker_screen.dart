import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';

const _kStore = 'omni_salt_sugar';

class SaltSugarTrackerScreen extends StatefulWidget {
  const SaltSugarTrackerScreen({super.key});

  @override
  State<SaltSugarTrackerScreen> createState() => _SaltSugarTrackerScreenState();
}

class _SaltSugarTrackerScreenState extends State<SaltSugarTrackerScreen> {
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

  Map<String, dynamic>? get _today {
    for (final e in _entries) {
      if (e['date'] == todayYmd()) return e;
    }
    return null;
  }

  List<FieldDef> _fields() => const [
        FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('salt_g', FieldKind.decimal, labelKey: 'salt_sugar.salt', hintKey: 'salt_sugar.salt_placeholder'),
        FieldDef('sugar_g', FieldKind.decimal, labelKey: 'salt_sugar.sugar', hintKey: 'salt_sugar.sugar_placeholder'),
        FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final existing = edit;
    final res = await showParityForm(
      context,
      titleKey: 'salt_sugar.log_today',
      fields: _fields(),
      initial: {'date': todayYmd(), 'salt_g': null, 'sugar_g': null, if (existing != null) ...existing},
      saveKey: 'common.save',
    );
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'salt_g': res['salt_g'] ?? 0,
      'sugar_g': res['sugar_g'] ?? 0,
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      _entries.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _entries.insert(0, entry);
      _entries.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  List<Object> _status(BuildContext context, dynamic value, double limit) {
    if (value is! num) return [context.t('salt_sugar.not_logged'), context.colors.textMuted];
    if (value.toDouble() > limit) return [context.t('salt_sugar.exceeds_limit'), context.colors.statusBad];
    return [context.t('status.good'), context.colors.statusGood];
  }

  double _weeklyAvg(String key) {
    final cutoff = ymd(DateTime.now().subtract(const Duration(days: 6)));
    final recent = _entries.where((e) => (e['date'] ?? '').toString().compareTo(cutoff) >= 0).toList();
    if (recent.isEmpty) return 0;
    return recent.fold<double>(0, (a, e) => a + ((e[key] as num?)?.toDouble() ?? 0)) / recent.length;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    const saltLimit = 5.0;
    const sugarLimit = 25.0;
    final today = _today;
    final saltStatus = _status(context, today?['salt_g'], saltLimit);
    final sugarStatus = _status(context, today?['sugar_g'], sugarLimit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'salt_sugar.title', icon: Icons.balance_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            ElevatedButton.icon(onPressed: () => _openForm(edit: today), icon: const Icon(Icons.edit_outlined, size: 16), label: Text(context.t('salt_sugar.log_today'))),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('salt_sugar.salt'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                    const SizedBox(height: 6),
                    Text('${today?['salt_g'] ?? '—'} ${context.t('salt_sugar.grams')} / $saltLimit ${context.t('salt_sugar.grams')}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: saltStatus[1] as Color)),
                    Text('${saltStatus[0]} · ${context.t('salt_sugar.salt_limit')}: $saltLimit ${context.t('salt_sugar.grams')}', style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('salt_sugar.sugar'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                    const SizedBox(height: 6),
                    Text('${today?['sugar_g'] ?? '—'} ${context.t('salt_sugar.grams')} / $sugarLimit ${context.t('salt_sugar.grams')}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: sugarStatus[1] as Color)),
                    Text('${sugarStatus[0]} · ${context.t('salt_sugar.sugar_limit')}: $sugarLimit ${context.t('salt_sugar.grams')}', style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: parityStat(context, label: context.t('salt_sugar.weekly_avg_salt'), value: '${_weeklyAvg('salt_g').toStringAsFixed(1)} ${context.t('salt_sugar.grams')}')),
            const SizedBox(width: 10),
            Expanded(child: parityStat(context, label: context.t('salt_sugar.weekly_avg_sugar'), value: '${_weeklyAvg('sugar_g').toStringAsFixed(1)} ${context.t('salt_sugar.grams')}')),
          ],
        ),
        const SizedBox(height: 14),
        Text('${context.t('salt_sugar.intake_history')} (${_entries.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('salt_sugar.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            parityLogRow(
              context,
              title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${context.t('salt_sugar.salt')}: ${e['salt_g'] ?? 0}${context.t('salt_sugar.grams')} · ${context.t('salt_sugar.sugar')}: ${e['sugar_g'] ?? 0}${context.t('salt_sugar.grams')}',
              subtitle: (e['notes'] ?? '').toString(),
              onEdit: () => _openForm(edit: e),
              onDelete: () => _delete(e),
            ),
        parityTip(context, 'salt_sugar'),
      ],
    );
  }
}

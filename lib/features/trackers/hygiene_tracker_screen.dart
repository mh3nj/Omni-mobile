import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';

const _kStore = 'omni_hygiene';

class HygieneTrackerScreen extends StatefulWidget {
  const HygieneTrackerScreen({super.key});

  @override
  State<HygieneTrackerScreen> createState() => _HygieneTrackerScreenState();
}

class _HygieneTrackerScreenState extends State<HygieneTrackerScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _loaded = false;
  String _date = todayYmd();

  static const _checks = [
    ['showerTaken', 'hygiene.shower'],
    ['teethBrushed', 'hygiene.teeth'],
    ['deodorantApplied', 'hygiene.deodorant'],
    ['perfumeApplied', 'hygiene.perfume'],
  ];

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

  Map<String, dynamic>? _entryFor(String d) {
    for (final e in _entries) {
      if (e['date'] == d) return e;
    }
    return null;
  }

  List<FieldDef> _fields() => [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        for (final c in _checks) FieldDef(c[0], FieldKind.toggle, labelKey: c[1]),
        const FieldDef('productName', FieldKind.text, labelKey: 'hygiene.product_name'),
        const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _entries) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final initial = <String, dynamic>{
      'date': _date,
      for (final c in _checks) c[0]: false,
      if (existing != null) ...existing,
    };
    final res = await showParityForm(context, titleKey: existing != null ? 'common.edit' : 'hygiene.log_today', fields: _fields(), initial: initial, saveKey: 'common.save');
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      for (final c in _checks) c[0]: res[c[0]] == true,
      if ((res['productName'] ?? '').toString().isNotEmpty) 'productName': res['productName'],
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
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

  bool _done(Map<String, dynamic>? e) => e != null && _checks.every((c) => e[c[0]] == true);

  int get _streak {
    var s = 0;
    var day = DateTime.now();
    while (true) {
      if (!_done(_entryFor(ymd(day)))) break;
      s++;
      day = day.subtract(const Duration(days: 1));
    }
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final today = _entryFor(_date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'hygiene.title', icon: Icons.clean_hands_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('hygiene.log_today'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 12),
        OmniCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('${context.t('hygiene.title')} · ${fmtDateShort(context, _date)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary))),
                  Text(_done(today) ? context.t('hygiene.done') : context.t('hygiene.not_yet'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _done(today) ? c.statusGood : c.statusWarn)),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final ch in _checks)
                    Chip(
                      avatar: Icon(today?[ch[0]] == true ? Icons.check_circle : Icons.radio_button_unchecked, size: 15, color: today?[ch[0]] == true ? c.statusGood : c.textMuted),
                      label: Text(context.t(ch[1])),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              if ((today?['productName'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${context.t('hygiene.product_name')}: ${today!['productName']}', style: TextStyle(fontSize: 12, color: c.textSecondary))),
              if ((today?['notes'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(today!['notes'].toString(), style: TextStyle(fontSize: 12, color: c.textSecondary))),
              if (today != null)
                Row(children: [
                  TextButton(onPressed: () => _openForm(edit: today), child: Text(context.t('common.edit'))),
                  TextButton(onPressed: () => _delete(today), child: Text(context.t('common.delete'), style: const TextStyle(color: Colors.red))),
                ]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: parityStat(context, label: context.t('common.day_streak'), value: '$_streak ${context.t('common.days')}')),
            const SizedBox(width: 10),
            Expanded(child: parityStat(context, label: context.t('common.total'), value: '${_entries.length}')),
          ],
        ),
        const SizedBox(height: 14),
        Text('${context.t('hygiene.history')} (${_entries.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('hygiene.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            parityLogRow(
              context,
              title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${_done(e) ? context.t('hygiene.done') : context.t('hygiene.not_yet')}',
              subtitle: '${[for (final ch in _checks) if (e[ch[0]] == true) context.t(ch[1])].join(' · ')}${(e['productName'] ?? '').toString().isNotEmpty ? '\n${context.t('hygiene.product_name')}: ${e['productName']}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
              onEdit: () => _openForm(edit: e),
              onDelete: () => _delete(e),
            ),
        parityTip(context, 'hygiene'),
      ],
    );
  }
}

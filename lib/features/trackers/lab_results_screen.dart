import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_lab_results';

class LabResultsScreen extends StatefulWidget {
  const LabResultsScreen({super.key});

  @override
  State<LabResultsScreen> createState() => _LabResultsScreenState();
}

class _LabResultsScreenState extends State<LabResultsScreen> {
  List<Map<String, dynamic>> _results = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    raw.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    if (mounted) setState(() { _results = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _results);

  List<FieldDef> _fields() => const [
        FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        FieldDef('testName', FieldKind.text, labelKey: 'lab.test_name', hintKey: 'lab.placeholder_test', requiredField: true),
        FieldDef('value', FieldKind.decimal, labelKey: 'lab.value', hintKey: 'lab.value_placeholder', requiredField: true),
        FieldDef('unit', FieldKind.text, labelKey: 'lab.unit', hintKey: 'lab.placeholder_unit'),
        FieldDef('normalRangeMin', FieldKind.decimal, labelKey: 'lab.normal_min', hintKey: 'lab.normal_min_placeholder'),
        FieldDef('normalRangeMax', FieldKind.decimal, labelKey: 'lab.normal_max', hintKey: 'lab.normal_max_placeholder'),
        FieldDef('notes', FieldKind.text, labelKey: 'lab.notes'),
      ];

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final initial = <String, dynamic>{
      'date': todayYmd(),
      if (edit != null) ...edit,
      if (edit != null && edit['normalRangeMin'] == null && edit['normalMin'] != null) 'normalRangeMin': edit['normalMin'],
      if (edit != null && edit['normalRangeMax'] == null && edit['normalMax'] != null) 'normalRangeMax': edit['normalMax'],
    };
    final res = await showParityForm(context, titleKey: edit != null ? 'lab.edit' : 'lab.add', fields: _fields(), initial: initial, saveKey: 'common.save');
    if (res == null) return;
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'date': res['date'] ?? todayYmd(),
      'testName': res['testName'],
      'value': res['value'],
      'unit': res['unit'] ?? '',
      if (res['normalRangeMin'] != null) 'normalRangeMin': res['normalRangeMin'],
      if (res['normalRangeMax'] != null) 'normalRangeMax': res['normalRangeMax'],
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      if (edit != null) {
        final i = _results.indexWhere((e) => e['id'] == edit['id']);
        if (i >= 0) _results[i] = entry; else _results.insert(0, entry);
      } else {
        _results.insert(0, entry);
      }
      _results.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'lab.delete_confirm')) return;
    setState(() => _results.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  double? _min(Map<String, dynamic> e) => ((e['normalRangeMin'] ?? e['normalMin']) as num?)?.toDouble();
  double? _max(Map<String, dynamic> e) => ((e['normalRangeMax'] ?? e['normalMax']) as num?)?.toDouble();

  List<Object> _status(BuildContext context, Map<String, dynamic> e) {
    final v = (e['value'] as num?)?.toDouble() ?? 0;
    final lo = _min(e);
    final hi = _max(e);
    if (lo != null && v < lo) return [context.t('lab.status_low'), context.colors.statusBad];
    if (hi != null && v > hi) return [context.t('lab.status_high'), context.colors.statusBad];
    if (lo != null || hi != null) return [context.t('lab.status_normal'), context.colors.statusGood];
    return [context.t('lab.status_recorded'), context.colors.textSecondary];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    var flagged = 0;
    for (final e in _results) {
      final st = _status(context, e);
      if (st[1] == c.statusBad) flagged++;
    }
    final latest = _results.isEmpty ? null : _results.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'lab.title', icon: Icons.science_outlined),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('lab.add')))),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('lab.all_results'), value: '${_results.length}'),
          parityStat(context, label: context.t('lab.status_normal'), value: '${_results.length - flagged}'),
          parityStat(context, label: context.t('lab.status_high'), value: '$flagged', valueColor: flagged > 0 ? c.statusWarn : c.textPrimary),
          parityStat(context, label: context.t('lab.test_name'), value: latest == null ? '—' : (latest['testName'] ?? '').toString()),
        ]),
        const SizedBox(height: 16),
        Text('${context.t('lab.all_results')} (${_results.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_results.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('lab.no_data_logged'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _results)
            Builder(builder: (ctx) {
              final st = _status(ctx, e);
              final hasRange = _min(e) != null || _max(e) != null;
              final range = hasRange ? ' · ${ctx.t('lab.normal_range')}: ${_min(e) ?? '-'} - ${_max(e) ?? '-'}' : '';
              return parityLogRow(
                ctx,
                title: '${e['testName']} · ${e['value']} ${e['unit'] ?? ''}',
                subtitle: '${st[0]} · ${fmtDateShort(ctx, (e['date'] ?? '').toString())}$range${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                onEdit: () => _openForm(edit: e),
                onDelete: () => _delete(e),
              );
            }),
        parityTip(context, 'lab'),
        OmniInfoCard(titleKey: 'lab.understanding_title', textKey: 'lab.understanding_text'),
      ],
    );
  }
}

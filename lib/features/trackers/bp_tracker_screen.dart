import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_bp';

class BpTrackerScreen extends StatefulWidget {
  const BpTrackerScreen({super.key});

  @override
  State<BpTrackerScreen> createState() => _BpTrackerScreenState();
}

class _BpTrackerScreenState extends State<BpTrackerScreen> {
  List<Map<String, dynamic>> _readings = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    if (mounted) setState(() { _readings = readList(_kStore); _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _readings);

  List<FieldDef> _fields() => const [
        FieldDef('systolic', FieldKind.integer, labelKey: 'blood_pressure.systolic', hintKey: 'blood_pressure.systolic_placeholder', requiredField: true),
        FieldDef('diastolic', FieldKind.integer, labelKey: 'blood_pressure.diastolic', hintKey: 'blood_pressure.diastolic_placeholder', requiredField: true),
        FieldDef('pulse', FieldKind.integer, labelKey: 'blood_pressure.pulse', hintKey: 'blood_pressure.pulse_placeholder', requiredField: true),
        FieldDef('notes', FieldKind.text, labelKey: 'blood_pressure.notes'),
      ];

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final res = await showParityForm(context, titleKey: edit != null ? 'blood_pressure.edit' : 'blood_pressure.add', fields: _fields(), initial: edit ?? const {}, saveKey: 'blood_pressure.save');
    if (res == null) return;
    final entry = {
      'id': edit?['id'] ?? newId(),
      'timestamp': edit?['timestamp'] ?? DateTime.now().toIso8601String(),
      'systolic': res['systolic'],
      'diastolic': res['diastolic'],
      'pulse': res['pulse'],
      'notes': (res['notes'] ?? '').toString().isEmpty ? null : res['notes'],
    };
    setState(() {
      if (edit != null) {
        final i = _readings.indexWhere((r) => r['id'] == edit['id']);
        if (i >= 0) _readings[i] = entry;
      } else {
        _readings.insert(0, entry);
      }
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    if (!await confirmDelete(context, 'blood_pressure.delete_confirm')) return;
    setState(() => _readings.removeWhere((x) => x['id'] == r['id']));
    await _persist();
  }

  int _n(dynamic v) => (v as num?)?.round() ?? 0;

  List<Object> _category(BuildContext context, int sys, int dia) {
    if (sys < 120 && dia < 80) return [context.t('blood_pressure.normal'), context.colors.statusGood];
    if (sys < 130 && dia < 80) return [context.t('blood_pressure.elevated'), context.colors.statusWarn];
    if (sys < 140 || dia < 90) return [context.t('blood_pressure.stage1'), context.colors.statusWarn];
    return [context.t('blood_pressure.stage2'), context.colors.statusBad];
  }

  DateTime? _ts(Map<String, dynamic> r) => DateTime.tryParse((r['timestamp'] ?? '').toString());

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final avgSys = _readings.isEmpty ? 0 : (_readings.fold<double>(0, (a, r) => a + _n(r['systolic'])) / _readings.length).round();
    final avgDia = _readings.isEmpty ? 0 : (_readings.fold<double>(0, (a, r) => a + _n(r['diastolic'])) / _readings.length).round();
    final avgPulse = _readings.isEmpty ? 0 : (_readings.fold<double>(0, (a, r) => a + _n(r['pulse'])) / _readings.length).round();
    final last = _readings.isEmpty ? null : _readings.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'blood_pressure.title', icon: Icons.favorite_outline),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('blood_pressure.add')))),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('blood_pressure.last'), value: last == null ? '—' : '${_n(last['systolic'])}/${_n(last['diastolic'])} ${context.t('common.mmhg')}'),
          parityStat(context, label: context.t('blood_pressure.average_bp'), value: _readings.isEmpty ? '—' : '$avgSys/$avgDia ${context.t('common.mmhg')}'),
          parityStat(context, label: context.t('blood_pressure.average_pulse'), value: _readings.isEmpty ? '—' : '$avgPulse ${context.t('common.bpm')}'),
          if (last != null)
            Builder(builder: (ctx) {
              final cat = _category(ctx, _n(last['systolic']), _n(last['diastolic']));
              return parityStat(ctx, label: ctx.t('blood_pressure.category'), value: cat[0] as String, valueColor: cat[1] as Color);
            }),
        ]),
        const SizedBox(height: 10),
        Text('${context.t('blood_pressure.target')}: < 130/80 ${context.t('common.mmhg')}', style: TextStyle(fontSize: 12.5, color: c.textSecondary)),
        const SizedBox(height: 16),
        Text('${context.t('blood_pressure.history')} (${_readings.length} ${context.t('blood_pressure.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_readings.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('blood_pressure.no_readings'), style: TextStyle(color: c.textMuted))))
        else
          for (final r in _readings)
            Builder(builder: (ctx) {
              final cat = _category(ctx, _n(r['systolic']), _n(r['diastolic']));
              final ts = _ts(r);
              return parityLogRow(
                ctx,
                title: '${_n(r['systolic'])}/${_n(r['diastolic'])} ${ctx.t('common.mmhg')} · ${_n(r['pulse'])} ${ctx.t('common.bpm')}',
                subtitle: '${cat[0]} · ${ts == null ? '' : DateFormat('MMM d, y HH:mm').format(ts)}${(r['notes'] ?? '').toString().isNotEmpty ? '\n${r['notes']}' : ''}',
                trailing: '${r['systolic']}/${r['diastolic']}',
                onEdit: () => _openForm(edit: r),
                onDelete: () => _delete(r),
              );
            }),
      ],
    );
  }
}

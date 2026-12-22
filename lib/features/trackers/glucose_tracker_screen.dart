import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_glucose';
const _kUnit = 'omni_glucose_unit';

class GlucoseTrackerScreen extends StatefulWidget {
  const GlucoseTrackerScreen({super.key});

  @override
  State<GlucoseTrackerScreen> createState() => _GlucoseTrackerScreenState();
}

class _GlucoseTrackerScreenState extends State<GlucoseTrackerScreen> {
  List<Map<String, dynamic>> _readings = [];
  bool _loaded = false;
  String _unit = 'mg/dL';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final u = LocalStore.instance.getString(_kUnit);
    if (mounted) {
      setState(() {
        _readings = readList(_kStore);
        _unit = (u == 'mmol/L') ? 'mmol/L' : 'mg/dL';
        _loaded = true;
      });
    }
  }

  Future<void> _persist() => writeList(_kStore, _readings);

  Future<void> _setUnit(String u) async {
    setState(() => _unit = u);
    await LocalStore.instance.setString(_kUnit, u);
  }

  List<FieldDef> _fields() => [
        const FieldDef('value', FieldKind.decimal, labelKey: 'glucose.value', hintKey: 'glucose.value_placeholder', requiredField: true),
        const FieldDef('type', FieldKind.choice, labelKey: 'glucose.type', options: [
          FieldOption('fasting', 'glucose.fasting'),
          FieldOption('pre_meal', 'glucose.pre_meal'),
          FieldOption('post_meal', 'glucose.post_meal'),
          FieldOption('bedtime', 'glucose.bedtime'),
          FieldOption('custom', 'glucose.custom'),
        ]),
        const FieldDef('customType', FieldKind.text, labelKey: 'glucose.type', hintKey: 'glucose.custom_type_placeholder', visibleWhen: _isCustom),
        const FieldDef('medicationType', FieldKind.choice, labelKey: 'glucose.log_medication', options: [
          FieldOption('none', 'common.none'),
          FieldOption('insulin', 'glucose.insulin_short'),
          FieldOption('pill', 'glucose.pill'),
        ]),
        const FieldDef('insulinDose', FieldKind.decimal, labelKey: 'glucose.insulin_dose', hintKey: 'glucose.insulin_placeholder', visibleWhen: _isInsulin),
        const FieldDef('pillName', FieldKind.text, labelKey: 'glucose.pill_name', hintKey: 'glucose.medication_placeholder', visibleWhen: _isPill),
        const FieldDef('notes', FieldKind.text, labelKey: 'glucose.notes', hintKey: 'glucose.context_placeholder'),
      ];

  static bool _isCustom(Map<String, dynamic> v) => v['type'] == 'custom';
  static bool _isInsulin(Map<String, dynamic> v) => v['medicationType'] == 'insulin';
  static bool _isPill(Map<String, dynamic> v) => v['medicationType'] == 'pill';

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final initial = edit == null
        ? {'type': 'fasting', 'medicationType': 'none'}
        : {...edit, if (edit['medicationType'] == null) 'medicationType': 'none'};
    final res = await showParityForm(context, titleKey: edit != null ? 'glucose.edit' : 'glucose.add', fields: _fields(), initial: initial, saveKey: 'glucose.save');
    if (res == null) return;
    final type = res['type'] == 'custom' ? ((res['customType'] ?? '').toString().isEmpty ? 'custom' : res['customType'].toString()) : res['type'];
    final med = res['medicationType'];
    final entry = <String, dynamic>{
      'id': edit?['id'] ?? newId(),
      'timestamp': edit?['timestamp'] ?? DateTime.now().toIso8601String(),
      'value': res['value'],
      'type': type,
      'unit': edit?['unit'] ?? _unit,
      if (med == 'insulin' || med == 'pill') 'medicationType': med,
      if (med == 'insulin' && res['insulinDose'] != null) 'insulinDose': res['insulinDose'],
      if (med == 'pill' && (res['pillName'] ?? '').toString().isNotEmpty) 'pillName': res['pillName'],
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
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
    if (!await confirmDelete(context, 'glucose.delete_confirm')) return;
    setState(() => _readings.removeWhere((x) => x['id'] == r['id']));
    await _persist();
  }

  String _typeLabel(BuildContext context, String type) {
    const map = {'fasting': 'glucose.fasting', 'pre_meal': 'glucose.pre_meal', 'post_meal': 'glucose.post_meal', 'bedtime': 'glucose.bedtime'};
    return map[type] == null ? type : context.t(map[type]!);
  }

  List<Object> _status(BuildContext context, double v) {
    if (v < 70) return [context.t('glucose.low'), context.colors.statusBad];
    if (v < 100) return [context.t('glucose.normal'), context.colors.statusGood];
    if (v < 140) return [context.t('glucose.elevated'), context.colors.statusWarn];
    return [context.t('glucose.high'), context.colors.statusBad];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final values = _readings.map((r) => (r['value'] as num?)?.toDouble() ?? 0).toList();
    final avg = values.isEmpty ? 0.0 : values.reduce((a, b) => a + b) / values.length;
    final min = values.isEmpty ? 0.0 : values.reduce((a, b) => a < b ? a : b);
    final max = values.isEmpty ? 0.0 : values.reduce((a, b) => a > b ? a : b);
    final last = values.isEmpty ? null : values.first;
    final mgAvg = _readings.isEmpty
        ? 0.0
        : _readings.fold<double>(0, (a, r) => a + (((r['value'] as num?)?.toDouble() ?? 0) * (r['unit'] == 'mmol/L' ? 18.018 : 1))) / _readings.length;
    final a1c = (mgAvg + 46.7) / 28.7;
    final a1cOn = a1c < 7.0;
    final fmt = (double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(
          context,
          titleKey: 'glucose.title',
          icon: Icons.bloodtype_outlined,
          trailing: PopupMenuButton<String>(
            initialValue: _unit,
            onSelected: _setUnit,
            itemBuilder: (_) => const [PopupMenuItem(value: 'mg/dL', child: Text('mg/dL')), PopupMenuItem(value: 'mmol/L', child: Text('mmol/L'))],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(border: Border.all(color: c.borderMedium), borderRadius: BorderRadius.circular(10)),
              child: Text(_unit, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('glucose.add')))),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('glucose.last'), value: last == null ? '—' : fmt(last), valueColor: last == null ? null : _status(context, last * (_unit == 'mmol/L' && _readings.first['unit'] == 'mg/dL' ? 1 : 1))[1] as Color),
          parityStat(context, label: context.t('glucose.average'), value: _readings.isEmpty ? '—' : fmt(avg)),
          parityStat(context, label: context.t('glucose.min_max'), value: _readings.isEmpty ? '—' : '${fmt(min)} / ${fmt(max)}'),
          parityStat(context, label: context.t('glucose.target'), value: '70-140'),
        ]),
        if (_readings.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OmniCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('glucose.hba1c_title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                        Text('${context.t('glucose.hba1c_based_on')} ${_readings.length} ${context.t('glucose.hba1c_readings')}', style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${a1c.toStringAsFixed(1)}%', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: a1cOn ? c.statusGood : c.statusWarn)),
                      Text(context.t(a1cOn ? 'glucose.hba1c_on_target' : 'glucose.hba1c_above_target'), style: TextStyle(fontSize: 11.5, color: a1cOn ? c.statusGood : c.statusWarn)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
        Text('${context.t('glucose.history')} (${_readings.length} ${context.t('glucose.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_readings.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('glucose.no_readings'), style: TextStyle(color: c.textMuted))))
        else
          for (final r in _readings)
            Builder(builder: (ctx) {
              final v = (r['value'] as num?)?.toDouble() ?? 0;
              final st = _status(ctx, r['unit'] == 'mmol/L' ? v * 18.018 : v);
              final ts = DateTime.tryParse((r['timestamp'] ?? '').toString());
              final extras = [
                if (r['medicationType'] == 'insulin') '${ctx.t('glucose.insulin_short')}${r['insulinDose'] != null ? ': ${r['insulinDose']}' : ''}',
                if (r['medicationType'] == 'pill') '${ctx.t('glucose.pill')}: ${r['pillName'] ?? ''}',
                if ((r['notes'] ?? '').toString().isNotEmpty) r['notes'].toString(),
              ];
              return parityLogRow(
                ctx,
                title: '${fmt(v)} ${r['unit'] ?? 'mg/dL'} · ${_typeLabel(ctx, (r['type'] ?? '').toString())}',
                subtitle: '${st[0]} · ${ts == null ? '' : DateFormat('MMM d, y HH:mm').format(ts)}${extras.isNotEmpty ? '\n${extras.join(' · ')}' : ''}',
                onEdit: () => _openForm(edit: r),
                onDelete: () => _delete(r),
              );
            }),
        if (keyExists(context, 'glucose.tip_title')) parityTip(context, 'glucose'),
      ],
    );
  }
}

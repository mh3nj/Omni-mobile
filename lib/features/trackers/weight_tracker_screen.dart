import 'dart:math' as math;
import 'dart:ui' as ui;

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_weight';
const _kHeight = 'omni_user_height';

class WeightTrackerScreen extends StatefulWidget {
  const WeightTrackerScreen({super.key});

  @override
  State<WeightTrackerScreen> createState() => _WeightTrackerScreenState();
}

class _WeightTrackerScreenState extends State<WeightTrackerScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _loaded = false;
  double _userHeight = 170;
  String _view = 'chart';
  String _date = todayYmd();
  bool _imperial = false;

  double get _toDisplay => _imperial ? 2.20462 : 1.0;
  double get _toKg => _imperial ? (1 / 2.20462) : 1.0;
  String get _unitLabel => _imperial ? 'lbs' : context.t('common.kg');
  double _fmtWeight(double kg) => (kg * _toDisplay * 10).round() / 10;
  String _wText(double kg) => '${_fmt(_fmtWeight(kg))} $_unitLabel';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final h = double.tryParse(LocalStore.instance.getString(_kHeight) ?? '');
    if (mounted) {
      setState(() {
        _entries = readList(_kStore);
        _entries.sort((a, b) => (a['date'] ?? '').toString().compareTo((b['date'] ?? '').toString()));
        _userHeight = h ?? 170;
        var imperial = false;
        final prefsRaw = LocalStore.instance.getString('omni_settings');
        if (prefsRaw != null && prefsRaw.isNotEmpty) {
          try {
            final prefs = jsonDecode(prefsRaw);
            if (prefs is Map && prefs['unitSystem'] == 'imperial') imperial = true;
          } catch (_) {}
        }
        _imperial = imperial;
        _loaded = true;
      });
    }
  }

  Future<void> _persist() => writeList(_kStore, _entries);

  double _bmi(double kg, double cm) {
    final m = cm / 100;
    return ((kg / (m * m)) * 10).round() / 10;
  }

  double _n(dynamic v, [double fallback = 0]) => (v as num?)?.toDouble() ?? fallback;

  List<Object> _category(BuildContext context, double bmi) {
    if (bmi < 18.5) return [context.t('weight.underweight'), context.colors.statusWarn];
    if (bmi < 25) return [context.t('weight.normal'), context.colors.statusGood];
    if (bmi < 30) return [context.t('weight.overweight'), context.colors.statusWarn];
    return [context.t('weight.obese'), context.colors.statusBad];
  }

  List<FieldDef> _fields() => [
        const FieldDef('date', FieldKind.date, labelKey: 'glucose.date_time'),
        const FieldDef('weight', FieldKind.decimal, labelKey: 'weight.weight', hintKey: 'weight.weight_placeholder', requiredField: true),
        const FieldDef('height', FieldKind.decimal, labelKey: 'weight.height'),
        const FieldDef('bodyFat', FieldKind.decimal, labelKey: 'weight.body_fat', hintKey: 'weight.body_fat_placeholder'),
        const FieldDef('muscle', FieldKind.decimal, labelKey: 'weight.muscle', hintKey: 'weight.muscle_placeholder'),
        const FieldDef('waist', FieldKind.decimal, labelKey: 'weight.waist', hintKey: 'weight.waist_placeholder'),
        const FieldDef('hip', FieldKind.decimal, labelKey: 'weight.hip', hintKey: 'weight.hip_placeholder'),
        const FieldDef('notes', FieldKind.text, labelKey: 'weight.notes'),
      ];

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    final existing = edit ?? _entries.where((e) => e['date'] == _date).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
    final initial = {
      'date': _date,
      'height': _userHeight,
      if (existing != null) ...existing,
      if (existing != null && existing['weight'] != null) 'weight': _fmtWeight(_n(existing['weight'])),
    };
    final res = await showParityForm(context, titleKey: existing != null ? 'weight.edit' : 'weight.add', fields: _fields(), initial: initial, saveKey: 'weight.save');
    if (res == null) return;
    final weight = _n(res['weight']) * _toKg;
    final height = _n(res['height'], _userHeight);
    if (weight <= 0 || height <= 0) return;
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      'weight': weight,
      'height': height,
      'bmi': _bmi(weight, height),
      if (res['bodyFat'] != null) 'bodyFat': res['bodyFat'],
      if (res['waist'] != null) 'waist': res['waist'],
      if (res['hip'] != null) 'hip': res['hip'],
      if (res['muscle'] != null) 'muscle': res['muscle'],
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      _entries.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _entries.add(entry);
      _entries.sort((a, b) => (a['date'] ?? '').toString().compareTo((b['date'] ?? '').toString()));
      _userHeight = height;
      _date = entry['date'].toString();
    });
    await LocalStore.instance.setString(_kHeight, height.toString());
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'weight.delete_confirm')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  String _fmt(double v, [int d = 1]) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(d);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final latest = _entries.isEmpty ? null : _entries.last;
    final first = _entries.isEmpty ? null : _entries.first;
    final latestBmi = latest == null ? null : _n(latest['bmi'], _bmi(_n(latest['weight']), _n(latest['height'], _userHeight)));
    final totalChange = latest == null || first == null ? 0.0 : _n(latest['weight']) - _n(first['weight']);
    final m = _userHeight / 100;
    final healthyMin = (18.5 * m * m * 10).round() / 10;
    final healthyMax = (24.9 * m * m * 10).round() / 10;
    final cat = latestBmi == null ? null : _category(context, latestBmi);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'weight.title', icon: Icons.monitor_weight_outlined),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('weight.add'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('weight.current_weight'), value: latest == null ? '—' : _wText(_n(latest['weight']))),
          parityStat(context, label: context.t('weight.bmi'), value: latestBmi?.toStringAsFixed(1) ?? '—', valueColor: cat?[1] as Color?, valueKey: null),
          parityStat(context, label: context.t('weight.range'), value: '${_fmt(_fmtWeight(healthyMin))} - ${_fmt(_fmtWeight(healthyMax))} $_unitLabel'),
          parityStat(context, label: context.t('weight.total_change'), value: '${totalChange > 0 ? '+' : ''}${_fmt(_fmtWeight(totalChange.abs()))} $_unitLabel'),
        ]),
        const SizedBox(height: 8),
        Text('${context.t('weight.target_bmi')} · ${context.t('weight.height')}: ${_fmt(_userHeight, 0)}${context.t('common.cm')}', style: TextStyle(fontSize: 12, color: c.textSecondary)),
        const SizedBox(height: 14),
        Row(
          children: [
            ChoiceChip(label: Text(context.t('weight.chart')), selected: _view == 'chart', onSelected: (_) => setState(() => _view = 'chart')),
            const SizedBox(width: 8),
            ChoiceChip(label: Text(context.t('weight.table')), selected: _view == 'table', onSelected: (_) => setState(() => _view = 'table')),
          ],
        ),
        const SizedBox(height: 10),
        OmniCard(
          child: _view == 'chart'
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('weight.weight_trend'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                    const SizedBox(height: 10),
                    if (_entries.length < 2)
                      Padding(padding: const EdgeInsets.symmetric(vertical: 30), child: Center(child: Text(context.t('weight.no_entries'), style: TextStyle(color: c.textMuted))))
                    else
                      SizedBox(
                        height: 160,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _WeightChartPainter(
                            values: [for (final e in _entries) _n(e['weight'])],
                            line: c.brand,
                            grid: c.border,
                          ),
                        ),
                      ),
                  ],
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: [
                      DataColumn(label: Text(context.t('common.date'))),
                      DataColumn(label: Text(context.t('weight.weight'))),
                      DataColumn(label: Text(context.t('weight.bmi'))),
                      DataColumn(label: Text(context.t('weight.body_fat'))),
                      DataColumn(label: Text(context.t('weight.waist'))),
                      DataColumn(label: Text(context.t('weight.muscle'))),
                    ],
                    rows: [
                      for (final e in _entries.reversed)
                        DataRow(cells: [
                          DataCell(Text(fmtDateShort(context, (e['date'] ?? '').toString()))),
                          DataCell(Text(_wText(_n(e['weight'])))),
                          DataCell(Text('${e['bmi'] ?? '-'}')),
                          DataCell(Text(e['bodyFat'] == null ? '-' : '${e['bodyFat']}%')),
                          DataCell(Text(e['waist'] == null ? '-' : '${e['waist']}${context.t('common.cm')}')),
                          DataCell(Text(e['muscle'] == null ? '-' : '${e['muscle']}%')),
                        ]),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 14),
        Text('${context.t('weight.history')} (${_entries.length} ${context.t('weight.entries')})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('weight.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries.reversed)
            parityLogRow(
              context,
              title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${_wText(_n(e['weight']))} · BMI ${e['bmi'] ?? '-'}',
              subtitle: '${e['bodyFat'] != null ? '${context.t('weight.body_fat')}: ${e['bodyFat']}% · ' : ''}${e['waist'] != null ? '${context.t('weight.waist')}: ${e['waist']}${context.t('common.cm')} · ' : ''}${e['hip'] != null ? '${context.t('weight.hip')}: ${e['hip']}${context.t('common.cm')} · ' : ''}${e['muscle'] != null ? '${context.t('weight.muscle')}: ${e['muscle']}%' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
              onEdit: () => _openForm(edit: e),
              onDelete: () => _delete(e),
            ),
        parityTip(context, 'weight'),
      ],
    );
  }
}

class _WeightChartPainter extends CustomPainter {
  final List<double> values;
  final Color line;
  final Color grid;
  _WeightChartPainter({required this.values, required this.line, required this.grid});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV).abs() < 0.01 ? 1.0 : (maxV - minV);
    final pad = range * 0.15;
    final lo = minV - pad;
    final hi = maxV + pad;
    final w = size.width - 8;
    final h = size.height - 8;
    double x(int i) => 4 + (values.length == 1 ? w / 2 : w * i / (values.length - 1));
    double y(double v) => 4 + h * (1 - (v - lo) / (hi - lo));
    final gp = Paint()..color = grid..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final yy = 4 + h * i / 3;
      canvas.drawLine(Offset(4, yy), Offset(size.width - 4, yy), gp);
    }
    final path = ui.Path()..moveTo(x(0), y(values[0]));
    for (var i = 1; i < values.length; i++) {
      path.lineTo(x(i), y(values[i]));
    }
    canvas.drawPath(path, Paint()..color = line..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeCap = StrokeCap.round);
    final dot = Paint()..color = line;
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(Offset(x(i), y(values[i])), 3.5, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _WeightChartPainter old) => old.values != values || old.line != line;
}

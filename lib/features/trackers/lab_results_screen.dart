import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/services/intelligence_engine.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_lab_results';

class _LabResult {
  final String id;
  final String testName;
  final double value;
  final String unit;
  final double? normalMin;
  final double? normalMax;
  final DateTime date;
  final String notes;

  _LabResult({
    required this.id,
    required this.testName,
    required this.value,
    this.unit = '',
    this.normalMin,
    this.normalMax,
    required this.date,
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'testName': testName,
        'value': value,
        'unit': unit,
        'normalMin': normalMin,
        'normalMax': normalMax,
        'date': DateFormat('yyyy-MM-dd').format(date),
        'notes': notes,
      };

  factory _LabResult.fromJson(Map<String, dynamic> j) => _LabResult(
        id: j['id'] as String,
        testName: j['testName'] as String,
        value: (j['value'] as num).toDouble(),
        unit: (j['unit'] as String?) ?? '',
        normalMin: (j['normalRangeMin'] ?? j['normalMin']) == null ? null : ((j['normalRangeMin'] ?? j['normalMin']) as num).toDouble(),
        normalMax: (j['normalRangeMax'] ?? j['normalMax']) == null ? null : ((j['normalRangeMax'] ?? j['normalMax']) as num).toDouble(),
        date: DateTime.parse(j['date'] as String),
        notes: (j['notes'] as String?) ?? '',
      );
}

class LabResultsScreen extends StatefulWidget {
  const LabResultsScreen({super.key});

  @override
  State<LabResultsScreen> createState() => _LabResultsScreenState();
}

class _LabResultsScreenState extends State<LabResultsScreen> {
  List<_LabResult> _results = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kStoreKey);
    setState(() {
      _results = raw.map(_LabResult.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _results.map((r) => r.toJson()).toList());

  Future<void> _add(String name, double value, String unit, double? min, double? max, String notes) async {
    setState(() {
      _results.insert(0, _LabResult(id: DateTime.now().microsecondsSinceEpoch.toString(), testName: name, value: value, unit: unit, normalMin: min, normalMax: max, date: DateTime.now(), notes: notes));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _results.removeWhere((r) => r.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddLabSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('lab.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final rawJson = _results.map((r) => r.toJson()).toList();
    final driftMarkers = IntelligenceEngine.analyzeLabDrift(rawJson);

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('lab.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Lab Drift Velocity Summary Card
            OmniCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.show_chart_rounded, size: 20, color: c.brand),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Lab Drift Velocity Engine',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          '${driftMarkers.length} tests',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c.brand),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Computes rate of change per month (slope/mo) and predicts boundary crossing timelines before lab limits are exceeded.',
                    style: TextStyle(fontSize: 11.5, color: c.textMuted, height: 1.35),
                  ),
                  const SizedBox(height: 12),

                  if (driftMarkers.isEmpty)
                    Text(context.t('lab.no_data_logged'), style: TextStyle(fontSize: 12, color: c.textMuted))
                  else
                    for (final m in driftMarkers.take(5))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: m.status == 'out_of_range'
                                    ? c.statusBad
                                    : (m.status == 'drifting_toward_high' || m.status == 'drifting_toward_low' ? c.statusWarn : c.statusGood),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(m.testName, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textPrimary)),
                            ),
                            Text(
                              '${m.latestValue} ${m.unit}${m.slopePerMonth != null ? ' (${m.slopePerMonth! >= 0 ? '+' : ''}${m.slopePerMonth}/mo)' : ''}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.textSecondary),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('lab.add'))),
            ),
            const SizedBox(height: 22),

            Text(context.t('lab.all_results'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            const SizedBox(height: 10),
            if (_results.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(child: Text(context.t('common.no_data'), style: TextStyle(color: c.textMuted))),
              )
            else
              for (final r in _results)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            color: (r.normalMin != null && r.value < r.normalMin!) || (r.normalMax != null && r.value > r.normalMax!)
                                ? c.statusWarn
                                : c.statusGood,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.testName, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                              Row(
                                children: [
                                  Text('${r.value} ${r.unit}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                  if (r.normalMin != null && r.normalMax != null) ...[
                                    const SizedBox(width: 8),
                                    Text('(${r.normalMin}–${r.normalMax})', style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                                  ],
                                ],
                              ),
                              Text(DateFormat('MMM d, y').format(r.date), style: TextStyle(fontSize: 11, color: c.textMuted)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(r.id)),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _AddLabSheet extends StatefulWidget {
  final Future<void> Function(String name, double value, String unit, double? min, double? max, String notes) onSubmit;
  const _AddLabSheet({required this.onSubmit});

  @override
  State<_AddLabSheet> createState() => _AddLabSheetState();
}

class _AddLabSheetState extends State<_AddLabSheet> {
  final _nameController = TextEditingController();
  final _valueController = TextEditingController();
  final _unitController = TextEditingController();
  final _minController = TextEditingController();
  final _maxController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _valueController.dispose();
    _unitController.dispose();
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 18),
              Text(context.t('lab.add'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),
              TextField(controller: _nameController, autofocus: true, decoration: InputDecoration(labelText: context.t('lab.placeholder_test'))),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _valueController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: context.t('lab.test_name')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: TextField(controller: _unitController, decoration: InputDecoration(labelText: context.t('lab.placeholder_unit')))),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _minController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: context.t('lab.normal_min')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _maxController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: context.t('lab.normal_max')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final name = _nameController.text.trim();
                    final value = double.tryParse(_valueController.text.trim());
                    if (name.isEmpty || value == null) return;
                    final min = double.tryParse(_minController.text.trim());
                    final max = double.tryParse(_maxController.text.trim());
                    await widget.onSubmit(name, value, _unitController.text.trim(), min, max, '');
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text(context.t('common.save')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

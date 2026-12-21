import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_glucose';
const _kTypes = ['fasting', 'pre_meal', 'post_meal', 'bedtime', 'custom'];
const _kUnits = ['mg/dL', 'mmol/L'];

class _Reading {
  final String id;
  final double value;
  final String type;
  final String unit;
  final DateTime time;
  final String notes;
  final String? customType;
  final String? insulinDose;
  final String? pillName;

  _Reading({required this.id, required this.value, required this.type, this.unit = 'mg/dL', required this.time, this.notes = '', this.customType, this.insulinDose, this.pillName});

  Map<String, dynamic> toJson() => {
        'id': id,
        'value': value,
        'type': type,
        'unit': unit,
        'time': time.toIso8601String(),
        'notes': notes,
        'customType': customType,
        'insulinDose': insulinDose,
        'pillName': pillName,
      };

  factory _Reading.fromJson(Map<String, dynamic> j) => _Reading(
        id: j['id'] as String,
        value: (j['value'] as num).toDouble(),
        type: j['type'] as String,
        unit: (j['unit'] as String?) ?? 'mg/dL',
        time: DateTime.parse(j['time'] as String),
        notes: (j['notes'] as String?) ?? '',
        customType: j['customType'] as String?,
        insulinDose: j['insulinDose'] as String?,
        pillName: j['pillName'] as String?,
      );
}

_GlucoseLevel _levelOf(double v) {
  if (v < 70) return _GlucoseLevel.bad;
  if (v < 100) return _GlucoseLevel.good;
  if (v < 140) return _GlucoseLevel.warn;
  return _GlucoseLevel.bad;
}

enum _GlucoseLevel { good, warn, bad }

class GlucoseTrackerScreen extends StatefulWidget {
  const GlucoseTrackerScreen({super.key});

  @override
  State<GlucoseTrackerScreen> createState() => _GlucoseTrackerScreenState();
}

class _GlucoseTrackerScreenState extends State<GlucoseTrackerScreen> {
  List<_Reading> _readings = [];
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
      _readings = raw.map(_Reading.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() async {
    await LocalStore.instance.setList(_kStoreKey, _readings.map((r) => r.toJson()).toList());
  }

  Future<void> _addReading(double value, String type, String notes, {String unit = 'mg/dL', String? customType, String? insulinDose, String? pillName}) async {
    setState(() {
      _readings.insert(0, _Reading(id: DateTime.now().microsecondsSinceEpoch.toString(), value: value, type: type, unit: unit, time: DateTime.now(), notes: notes, customType: customType, insulinDose: insulinDose, pillName: pillName));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _readings.removeWhere((r) => r.id == id));
    await _persist();
  }

  Color _colorFor(_GlucoseLevel l, OmniColors c) {
    switch (l) {
      case _GlucoseLevel.good:
        return c.statusGood;
      case _GlucoseLevel.warn:
        return c.statusWarn;
      case _GlucoseLevel.bad:
        return c.statusBad;
    }
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddReadingSheet(onSubmit: _addReading),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }

    final avg = _readings.isEmpty ? null : _readings.map((r) => r.value).reduce((a, b) => a + b) / _readings.length;
    final last = _readings.isEmpty ? null : _readings.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.bloodtype_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('glucose.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 18),

        Row(
          children: [
            Expanded(
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('glucose.last'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    if (last == null)
                      Text(context.t('common.no_data'), style: TextStyle(fontSize: 13, color: c.textMuted))
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text('${last.value.toStringAsFixed(0)}', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: _colorFor(_levelOf(last.value), c))),
                          const SizedBox(width: 5),
                          Text(context.t('common.mg_dl'), style: TextStyle(fontSize: 12, color: c.textTertiary)),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('glucose.average'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    if (avg == null)
                      Text(context.t('common.no_data'), style: TextStyle(fontSize: 13, color: c.textMuted))
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(avg.toStringAsFixed(0), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          const SizedBox(width: 5),
                          Text(context.t('common.mg_dl'), style: TextStyle(fontSize: 12, color: c.textTertiary)),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _Hba1cCard(readings: _readings),

        const SizedBox(height: 16),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _openAddSheet,
            icon: const Icon(Icons.add, size: 18),
            label: Text(context.t('glucose.add')),
          ),
        ),
        const SizedBox(height: 22),

        Text(context.t('glucose.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),

        if (_readings.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('glucose.no_readings'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final r in _readings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(color: _colorFor(_levelOf(r.value), c), shape: BoxShape.circle),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${r.value.toStringAsFixed(0)} ${context.t('common.mg_dl')} · ${context.t('glucose.${r.type}')}',
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              const SizedBox(height: 2),
                              Text(DateFormat('MMM d, HH:mm').format(r.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close, size: 17, color: c.textMuted),
                          onPressed: () => _delete(r.id),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _AddReadingSheet extends StatefulWidget {
  final Future<void> Function(double value, String type, String notes, {String unit, String? customType, String? insulinDose, String? pillName}) onSubmit;
  const _AddReadingSheet({required this.onSubmit});

  @override
  State<_AddReadingSheet> createState() => _AddReadingSheetState();
}

class _AddReadingSheetState extends State<_AddReadingSheet> {
  final _valueController = TextEditingController();
  final _notesController = TextEditingController();
  final _customTypeController = TextEditingController();
  final _insulinController = TextEditingController();
  final _pillController = TextEditingController();
  String _type = 'fasting';
  String _unit = 'mg/dL';
  bool _showMedication = false;
  String _medType = 'insulin';

  @override
  void dispose() {
    _valueController.dispose();
    _notesController.dispose();
    _customTypeController.dispose();
    _insulinController.dispose();
    _pillController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4))),
              ),
              const SizedBox(height: 18),
              Text(context.t('glucose.add'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),

              // Unit dropdown
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _valueController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      autofocus: true,
                      decoration: InputDecoration(labelText: context.t('glucose.value')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: c.bgTertiary,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: c.border),
                    ),
                    child: DropdownButton<String>(
                      value: _unit,
                      underline: const SizedBox(),
                      isDense: true,
                      items: _kUnits.map((u) => DropdownMenuItem(value: u, child: Text(u, style: TextStyle(fontSize: 13, color: c.textPrimary)))).toList(),
                      onChanged: (v) => setState(() => _unit = v ?? 'mg/dL'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Reading type
              Text(context.t('glucose.type'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in _kTypes)
                    ChoiceChip(
                      label: Text(type == 'custom' ? context.t('glucose.custom') : context.t('glucose.$type')),
                      selected: _type == type,
                      onSelected: (_) => setState(() => _type = type),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _type == type ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.5),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              if (_type == 'custom') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _customTypeController,
                  decoration: InputDecoration(labelText: context.t('glucose.custom_type_placeholder')),
                ),
              ],
              const SizedBox(height: 14),

              // Medication toggle
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.t('glucose.log_medication'), style: TextStyle(fontSize: 13, color: c.textSecondary)),
                value: _showMedication,
                onChanged: (v) => setState(() => _showMedication = v),
                activeColor: c.brand,
              ),
              if (_showMedication) ...[
                Row(
                  children: [
                    ChoiceChip(
                      label: Text(context.t('glucose.insulin_short')),
                      selected: _medType == 'insulin',
                      onSelected: (_) => setState(() => _medType = 'insulin'),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _medType == 'insulin' ? c.brandInk : c.textSecondary, fontSize: 12.5),
                      backgroundColor: c.bgTertiary,
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(context.t('glucose.pill')),
                      selected: _medType == 'pill',
                      onSelected: (_) => setState(() => _medType = 'pill'),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _medType == 'pill' ? c.brandInk : c.textSecondary, fontSize: 12.5),
                      backgroundColor: c.bgTertiary,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_medType == 'insulin')
                  TextField(
                    controller: _insulinController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: context.t('glucose.insulin_dose')),
                  )
                else
                  TextField(
                    controller: _pillController,
                    decoration: InputDecoration(labelText: context.t('glucose.pill_name')),
                  ),
              ],

              const SizedBox(height: 14),
              TextField(
                controller: _notesController,
                decoration: InputDecoration(labelText: context.t('glucose.notes')),
                maxLines: 2,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final value = double.tryParse(_valueController.text.trim());
                    if (value == null) return;
                    await widget.onSubmit(
                      value,
                      _type,
                      _notesController.text.trim(),
                      unit: _unit,
                      customType: _type == 'custom' ? _customTypeController.text.trim() : null,
                      insulinDose: _showMedication && _medType == 'insulin' ? _insulinController.text.trim() : null,
                      pillName: _showMedication && _medType == 'pill' ? _pillController.text.trim() : null,
                    );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text(context.t('glucose.save')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hba1cCard extends StatelessWidget {
  final List<_Reading> readings;
  const _Hba1cCard({required this.readings});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = DateTime.now();
    final ninetyDaysAgo = now.subtract(const Duration(days: 90));
    final recent = readings.where((r) => !r.time.isBefore(ninetyDaysAgo)).toList();

    if (recent.isEmpty) {
      return OmniCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(Icons.insights_outlined, size: 28, color: c.textMuted),
            const SizedBox(height: 8),
            Text(context.t('hba1c.no_data'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.textMuted)),
            const SizedBox(height: 4),
            Text(context.t('hba1c.need_readings'), textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: c.textTertiary)),
          ],
        ),
      );
    }

    final avg = recent.map((r) => r.value).reduce((a, b) => a + b) / recent.length;
    final estimated = (avg + 46.7) / 28.7;
    final estimatedRound = (estimated * 10).round() / 10;
    final avgRound = avg.round();

    final thirtyDaysAgo = now.subtract(const Duration(days: 30));
    final sixtyDaysAgo = now.subtract(const Duration(days: 60));
    final last30 = recent.where((r) => !r.time.isBefore(thirtyDaysAgo)).toList();
    final prev30 = recent.where((r) => !r.time.isBefore(sixtyDaysAgo) && r.time.isBefore(thirtyDaysAgo)).toList();
    String trend = context.t('hba1c.stable');
    if (last30.isNotEmpty && prev30.isNotEmpty) {
      final lastAvg = last30.map((r) => r.value).reduce((a, b) => a + b) / last30.length;
      final prevAvg = prev30.map((r) => r.value).reduce((a, b) => a + b) / prev30.length;
      if (lastAvg < prevAvg - 5) {
        trend = context.t('hba1c.improving');
      } else if (lastAvg > prevAvg + 5) {
        trend = context.t('hba1c.worsening');
      }
    }

    final statusColor = estimatedRound < 7
        ? Colors.greenAccent
        : estimatedRound < 8
            ? Colors.amberAccent
            : Colors.redAccent;
    final statusText = estimatedRound < 7
        ? context.t('hba1c.on_target')
        : estimatedRound < 8
            ? context.t('hba1c.above_target')
            : context.t('hba1c.high_risk');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF8B5CF6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('hba1c.estimated'), style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5)),
                    const SizedBox(height: 4),
                    Text('$estimatedRound%', style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
                    Text(statusText, style: TextStyle(color: statusColor, fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(context.t('hba1c.average_glucose'), style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5)),
                    const SizedBox(height: 4),
                    Text('$avgRound mg/dL', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                    Text(trend, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11.5)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(context.t('hba1c.based_on'), style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
              Text(context.t('hba1c.target'), style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${recent.length} ${context.t('hba1c.readings')}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
              Text('< 7.0%', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (estimated / 14).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('0%', style: TextStyle(color: Colors.white70, fontSize: 10.5)),
              Text(context.t('hba1c.target_value'), style: TextStyle(color: Colors.white70, fontSize: 10.5)),
              const Text('14%', style: TextStyle(color: Colors.white70, fontSize: 10.5)),
            ],
          ),
        ],
      ),
    );
  }
}

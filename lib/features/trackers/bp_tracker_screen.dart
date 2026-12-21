import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_bp';

class _BpReading {
  final String id;
  final int systolic;
  final int diastolic;
  final int? pulse;
  final DateTime time;
  final String notes;

  _BpReading({
    required this.id,
    required this.systolic,
    required this.diastolic,
    this.pulse,
    required this.time,
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'systolic': systolic,
        'diastolic': diastolic,
        'pulse': pulse,
        'time': time.toIso8601String(),
        'notes': notes,
      };

  factory _BpReading.fromJson(Map<String, dynamic> j) => _BpReading(
        id: j['id'] as String,
        systolic: (j['systolic'] as num).toInt(),
        diastolic: (j['diastolic'] as num).toInt(),
        pulse: j['pulse'] == null ? null : (j['pulse'] as num).toInt(),
        time: DateTime.parse(j['time'] as String),
        notes: (j['notes'] as String?) ?? '',
      );
}

_BpLevel _bpLevel(int sys, int dia) {
  if (sys >= 140 || dia >= 90) return _BpLevel.bad;
  if (sys >= 130 || dia >= 80) return _BpLevel.warn;
  return _BpLevel.good;
}

enum _BpLevel { good, warn, bad }

class BpTrackerScreen extends StatefulWidget {
  const BpTrackerScreen({super.key});

  @override
  State<BpTrackerScreen> createState() => _BpTrackerScreenState();
}

class _BpTrackerScreenState extends State<BpTrackerScreen> {
  List<_BpReading> _readings = [];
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
      _readings = raw.map(_BpReading.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _readings.map((r) => r.toJson()).toList());

  Future<void> _add(int sys, int dia, int? pulse) async {
    setState(() {
      _readings.insert(0, _BpReading(id: DateTime.now().microsecondsSinceEpoch.toString(), systolic: sys, diastolic: dia, pulse: pulse, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _readings.removeWhere((r) => r.id == id));
    await _persist();
  }

  Color _colorFor(_BpLevel l, OmniColors c) {
    switch (l) {
      case _BpLevel.good:
        return c.statusGood;
      case _BpLevel.warn:
        return c.statusWarn;
      case _BpLevel.bad:
        return c.statusBad;
    }
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddBpSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final last = _readings.isEmpty ? null : _readings.first;
    final avgSys = _readings.isEmpty ? null : _readings.map((r) => r.systolic).reduce((a, b) => a + b) / _readings.length;
    final avgDia = _readings.isEmpty ? null : _readings.map((r) => r.diastolic).reduce((a, b) => a + b) / _readings.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.favorite_border, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('blood_pressure.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                    Text(context.t('blood_pressure.last'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    if (last == null)
                      Text(context.t('common.no_data'), style: TextStyle(fontSize: 13, color: c.textMuted))
                    else
                      Text('${last.systolic}/${last.diastolic}',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _colorFor(_bpLevel(last.systolic, last.diastolic), c))),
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
                    Text(context.t('blood_pressure.average_bp'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    if (avgSys == null || avgDia == null)
                      Text(context.t('common.no_data'), style: TextStyle(fontSize: 13, color: c.textMuted))
                    else
                      Text('${avgSys.toStringAsFixed(0)}/${avgDia.toStringAsFixed(0)}',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _openAddSheet,
            icon: const Icon(Icons.add, size: 18),
            label: Text(context.t('blood_pressure.add')),
          ),
        ),
        const SizedBox(height: 22),
        Text(context.t('blood_pressure.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_readings.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('common.no_data'), style: TextStyle(color: c.textMuted))),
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
                          decoration: BoxDecoration(color: _colorFor(_bpLevel(r.systolic, r.diastolic), c), shape: BoxShape.circle),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${r.systolic}/${r.diastolic} ${context.t('common.mmhg')}${r.pulse != null ? ' · ${r.pulse} ${context.t('common.bpm')}' : ''}',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary),
                              ),
                              const SizedBox(height: 2),
                              Text(DateFormat('MMM d, HH:mm').format(r.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 17, color: c.textMuted), onPressed: () => _delete(r.id)),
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

class _AddBpSheet extends StatefulWidget {
  final Future<void> Function(int sys, int dia, int? pulse) onSubmit;
  const _AddBpSheet({required this.onSubmit});

  @override
  State<_AddBpSheet> createState() => _AddBpSheetState();
}

class _AddBpSheetState extends State<_AddBpSheet> {
  final _sysController = TextEditingController();
  final _diaController = TextEditingController();
  final _pulseController = TextEditingController();

  @override
  void dispose() {
    _sysController.dispose();
    _diaController.dispose();
    _pulseController.dispose();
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 18),
            Text(context.t('blood_pressure.add'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _sysController,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    decoration: InputDecoration(labelText: context.t('blood_pressure.systolic')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _diaController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: context.t('blood_pressure.diastolic')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _pulseController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: context.t('blood_pressure.pulse')),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final sys = int.tryParse(_sysController.text.trim());
                  final dia = int.tryParse(_diaController.text.trim());
                  if (sys == null || dia == null) return;
                  final pulse = int.tryParse(_pulseController.text.trim());
                  await widget.onSubmit(sys, dia, pulse);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('blood_pressure.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

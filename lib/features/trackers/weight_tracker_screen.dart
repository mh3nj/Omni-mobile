import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_weight';
const _kHeightKey = 'omni_height_cm';

class _WeightEntry {
  final String id;
  final double kg;
  final DateTime time;
  _WeightEntry({required this.id, required this.kg, required this.time});

  Map<String, dynamic> toJson() => {'id': id, 'kg': kg, 'time': time.toIso8601String()};
  factory _WeightEntry.fromJson(Map<String, dynamic> j) =>
      _WeightEntry(id: j['id'] as String, kg: (j['kg'] as num).toDouble(), time: DateTime.parse(j['time'] as String));
}

class WeightTrackerScreen extends StatefulWidget {
  const WeightTrackerScreen({super.key});

  @override
  State<WeightTrackerScreen> createState() => _WeightTrackerScreenState();
}

class _WeightTrackerScreenState extends State<WeightTrackerScreen> {
  List<_WeightEntry> _entries = [];
  double? _heightCm;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kStoreKey);
    final h = LocalStore.instance.getString(_kHeightKey);
    setState(() {
      _entries = raw.map(_WeightEntry.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _heightCm = h == null ? null : double.tryParse(h);
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  Future<void> _add(double kg) async {
    setState(() {
      _entries.insert(0, _WeightEntry(id: DateTime.now().microsecondsSinceEpoch.toString(), kg: kg, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _setHeight(double cm) async {
    setState(() => _heightCm = cm);
    await LocalStore.instance.setString(_kHeightKey, cm.toString());
  }

  Future<void> _delete(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await _persist();
  }

  double? get _bmi {
    if (_entries.isEmpty || _heightCm == null || _heightCm == 0) return null;
    final m = _heightCm! / 100;
    return _entries.first.kg / (m * m);
  }

  String _bmiLabel(double bmi, BuildContext context) {
    if (bmi < 18.5) return context.t('weight.underweight');
    if (bmi < 25) return context.t('weight.normal');
    if (bmi < 30) return context.t('weight.overweight');
    return context.t('weight.obese');
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddWeightSheet(heightCm: _heightCm, onSubmitWeight: _add, onSubmitHeight: _setHeight),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final bmi = _bmi;
    final trend = _entries.length >= 2 ? _entries.first.kg - _entries[1].kg : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.monitor_weight_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('weight.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                    Text(context.t('weight.current_weight'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    if (_entries.isEmpty)
                      Text(context.t('common.no_data'), style: TextStyle(fontSize: 13, color: c.textMuted))
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text('${_entries.first.kg.toStringAsFixed(1)}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          const SizedBox(width: 4),
                          Text(context.t('common.kg'), style: TextStyle(fontSize: 12, color: c.textTertiary)),
                          if (trend != null) ...[
                            const SizedBox(width: 8),
                            Icon(trend > 0 ? Icons.arrow_upward : (trend < 0 ? Icons.arrow_downward : Icons.remove), size: 12, color: c.textMuted),
                          ],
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
                    Text(context.t('weight.bmi'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    if (bmi == null)
                      Text(context.t('common.no_data'), style: TextStyle(fontSize: 13, color: c.textMuted))
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(bmi.toStringAsFixed(1), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          const SizedBox(width: 6),
                          Text(_bmiLabel(bmi, context), style: TextStyle(fontSize: 11, color: c.textTertiary)),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('weight.add'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('weight.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('weight.no_entries'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final e in _entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('${e.kg.toStringAsFixed(1)} kg', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                        ),
                        Text(DateFormat('MMM d, HH:mm').format(e.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(e.id)),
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

class _AddWeightSheet extends StatefulWidget {
  final double? heightCm;
  final Future<void> Function(double kg) onSubmitWeight;
  final Future<void> Function(double cm) onSubmitHeight;
  const _AddWeightSheet({required this.heightCm, required this.onSubmitWeight, required this.onSubmitHeight});

  @override
  State<_AddWeightSheet> createState() => _AddWeightSheetState();
}

class _AddWeightSheetState extends State<_AddWeightSheet> {
  final _weightController = TextEditingController();
  late final TextEditingController _heightController = TextEditingController(text: widget.heightCm?.toString() ?? '');

  @override
  void dispose() {
    _weightController.dispose();
    _heightController.dispose();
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
            Text(context.t('weight.add'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            TextField(
              controller: _weightController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: '${context.t('weight.weight')} (kg)'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _heightController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: '${context.t('weight.height')} (cm)'),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final kg = double.tryParse(_weightController.text.trim());
                  if (kg == null) return;
                  final h = double.tryParse(_heightController.text.trim());
                  if (h != null) await widget.onSubmitHeight(h);
                  await widget.onSubmitWeight(kg);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('weight.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

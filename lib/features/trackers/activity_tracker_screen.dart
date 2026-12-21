import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_activity';
const _kIntensities = ['light', 'moderate', 'intense'];

class _ActivityEntry {
  final String id;
  final int durationMin;
  final String intensity;
  final int? calories;
  final DateTime time;
  final String notes;

  _ActivityEntry({
    required this.id,
    required this.durationMin,
    required this.intensity,
    this.calories,
    required this.time,
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'durationMin': durationMin,
        'intensity': intensity,
        'calories': calories,
        'time': time.toIso8601String(),
        'notes': notes,
      };

  factory _ActivityEntry.fromJson(Map<String, dynamic> j) => _ActivityEntry(
        id: j['id'] as String,
        durationMin: (j['durationMin'] as num).toInt(),
        intensity: j['intensity'] as String,
        calories: j['calories'] == null ? null : (j['calories'] as num).toInt(),
        time: DateTime.parse(j['time'] as String),
        notes: (j['notes'] as String?) ?? '',
      );
}

class ActivityTrackerScreen extends StatefulWidget {
  const ActivityTrackerScreen({super.key});

  @override
  State<ActivityTrackerScreen> createState() => _ActivityTrackerScreenState();
}

class _ActivityTrackerScreenState extends State<ActivityTrackerScreen> {
  List<_ActivityEntry> _entries = [];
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
      _entries = raw.map(_ActivityEntry.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  Future<void> _add(int duration, String intensity, int? calories) async {
    setState(() {
      _entries.insert(0, _ActivityEntry(id: DateTime.now().microsecondsSinceEpoch.toString(), durationMin: duration, intensity: intensity, calories: calories, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddActivitySheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final totalDuration = _entries.fold(0, (sum, e) => sum + e.durationMin);
    final totalCalories = _entries.fold(0, (sum, e) => sum + (e.calories ?? 0));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.fitness_center_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('activity.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                    Text(context.t('activity.total_duration'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('$totalDuration ${context.t('common.min')}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.textPrimary)),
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
                    Text(context.t('activity.total_calories'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('$totalCalories ${context.t('activity.calories_abbr')}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('activity.add'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('activity.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('common.no_data'), style: TextStyle(color: c.textMuted))),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${e.durationMin} ${context.t('common.min')} · ${context.t('activity.${e.intensity}')}${e.calories != null ? ' · ${e.calories} ${context.t('activity.calories_abbr')}' : ''}',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary),
                              ),
                              const SizedBox(height: 2),
                              Text(DateFormat('MMM d, HH:mm').format(e.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 17, color: c.textMuted), onPressed: () => _delete(e.id)),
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

class _AddActivitySheet extends StatefulWidget {
  final Future<void> Function(int duration, String intensity, int? calories) onSubmit;
  const _AddActivitySheet({required this.onSubmit});

  @override
  State<_AddActivitySheet> createState() => _AddActivitySheetState();
}

class _AddActivitySheetState extends State<_AddActivitySheet> {
  final _durationController = TextEditingController();
  final _caloriesController = TextEditingController();
  String _intensity = 'moderate';

  @override
  void dispose() {
    _durationController.dispose();
    _caloriesController.dispose();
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
            Text(context.t('activity.add'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            TextField(
              controller: _durationController,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: '${context.t('activity.duration')} (${context.t('common.min')})'),
            ),
            const SizedBox(height: 14),
            Text(context.t('activity.intensity'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final level in _kIntensities)
                  ChoiceChip(
                    label: Text(context.t('activity.$level')),
                    selected: _intensity == level,
                    onSelected: (_) => setState(() => _intensity = level),
                    selectedColor: c.brand,
                    labelStyle: TextStyle(color: _intensity == level ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.5),
                    backgroundColor: c.bgTertiary,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _caloriesController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: '${context.t('activity.calories')} (${context.t('activity.calories_abbr')})'),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final duration = int.tryParse(_durationController.text.trim());
                  if (duration == null) return;
                  final calories = int.tryParse(_caloriesController.text.trim());
                  await widget.onSubmit(duration, _intensity, calories);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('activity.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

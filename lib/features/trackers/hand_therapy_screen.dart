import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_hand_therapy';

const _kExercises = [
  'finger_stretches',
  'fist_clenches',
  'prayer_stretch',
  'thumb_touches',
  'wrist_circles',
  'wrist_flex_extend',
];

class _HandSession {
  final String id;
  final String exercise;
  final int reps;
  final int? painBefore;
  final int? painAfter;
  final DateTime time;

  _HandSession({required this.id, required this.exercise, required this.reps, this.painBefore, this.painAfter, required this.time});

  Map<String, dynamic> toJson() => {
        'id': id,
        'exercise': exercise,
        'reps': reps,
        'painBefore': painBefore,
        'painAfter': painAfter,
        'time': time.toIso8601String(),
      };

  factory _HandSession.fromJson(Map<String, dynamic> j) => _HandSession(
        id: j['id'] as String,
        exercise: j['exercise'] as String,
        reps: (j['reps'] as num).toInt(),
        painBefore: j['painBefore'] == null ? null : (j['painBefore'] as num).toInt(),
        painAfter: j['painAfter'] == null ? null : (j['painAfter'] as num).toInt(),
        time: DateTime.parse(j['time'] as String),
      );
}

class HandTherapyScreen extends StatefulWidget {
  const HandTherapyScreen({super.key});

  @override
  State<HandTherapyScreen> createState() => _HandTherapyScreenState();
}

class _HandTherapyScreenState extends State<HandTherapyScreen> {
  List<_HandSession> _sessions = [];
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
      _sessions = raw.map(_HandSession.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _sessions.map((s) => s.toJson()).toList());

  Future<void> _add(String exercise, int reps, int? painBefore, int? painAfter) async {
    setState(() {
      _sessions.insert(0, _HandSession(id: DateTime.now().microsecondsSinceEpoch.toString(), exercise: exercise, reps: reps, painBefore: painBefore, painAfter: painAfter, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _sessions.removeWhere((s) => s.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddHandSessionSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('hand.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final withPain = _sessions.where((s) => s.painBefore != null && s.painAfter != null).toList();
    final avgReduction = withPain.isEmpty ? null : withPain.map((s) => s.painBefore! - s.painAfter!).reduce((a, b) => a + b) / withPain.length;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('hand.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.back_hand_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('hand.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                    Text(context.t('hand.total_sessions'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('${_sessions.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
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
                    Text(context.t('hand.avg_pain_reduction'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text(avgReduction == null ? context.t('common.no_data') : '-${avgReduction.toStringAsFixed(1)}',
                        style: TextStyle(fontSize: avgReduction == null ? 13 : 22, fontWeight: FontWeight.w800, color: avgReduction == null ? c.textMuted : c.statusGood)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('hand.log_exercise'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('hand.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_sessions.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('hand.no_exercises'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final s in _sessions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${context.t('hand.${s.exercise}')} · ${s.reps} ${context.t('hand.reps')}', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              if (s.painBefore != null && s.painAfter != null)
                                Text('${context.t('hand.pain')}: ${s.painBefore} → ${s.painAfter}', style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                              Text(DateFormat('MMM d, HH:mm').format(s.time), style: TextStyle(fontSize: 11, color: c.textMuted)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(s.id)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    ),
      ),
    );
  }
}

class _AddHandSessionSheet extends StatefulWidget {
  final Future<void> Function(String exercise, int reps, int? painBefore, int? painAfter) onSubmit;
  const _AddHandSessionSheet({required this.onSubmit});

  @override
  State<_AddHandSessionSheet> createState() => _AddHandSessionSheetState();
}

class _AddHandSessionSheetState extends State<_AddHandSessionSheet> {
  String _exercise = _kExercises.first;
  final _repsController = TextEditingController(text: '10');
  int _painBefore = 3;
  int _painAfter = 2;

  @override
  void dispose() {
    _repsController.dispose();
    super.dispose();
  }

  Widget _painSelector(String label, int value, ValueChanged<int> onChanged, OmniColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
        const SizedBox(height: 8),
        Row(
          children: List.generate(5, (i) {
            final level = i + 1;
            final selected = value == level;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => onChanged(level),
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: selected ? c.brand : c.bgTertiary, borderRadius: BorderRadius.circular(9)),
                  child: Text('$level', style: TextStyle(color: selected ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w700, fontSize: 12.5)),
                ),
              ),
            );
          }),
        ),
      ],
    );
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
              Text(context.t('hand.log_exercise'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 16),
              Text(context.t('hand.select_exercise'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final ex in _kExercises)
                    ChoiceChip(
                      label: Text(context.t('hand.$ex')),
                      selected: _exercise == ex,
                      onSelected: (_) => setState(() => _exercise = ex),
                      selectedColor: c.brand,
                      labelStyle: TextStyle(color: _exercise == ex ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.5),
                      backgroundColor: c.bgTertiary,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _repsController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: context.t('hand.reps_placeholder')),
              ),
              const SizedBox(height: 14),
              _painSelector(context.t('hand.pain_before'), _painBefore, (v) => setState(() => _painBefore = v), c),
              const SizedBox(height: 14),
              _painSelector(context.t('hand.pain_after'), _painAfter, (v) => setState(() => _painAfter = v), c),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final reps = int.tryParse(_repsController.text.trim()) ?? 0;
                    await widget.onSubmit(_exercise, reps, _painBefore, _painAfter);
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

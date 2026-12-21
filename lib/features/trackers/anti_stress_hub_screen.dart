import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_stress_sessions';

class _SessionType {
  final String id;
  final String labelKey;
  final IconData icon;
  const _SessionType(this.id, this.labelKey, this.icon);
}

const _kTypes = [
  _SessionType('breathe', 'stress.breathe', Icons.air),
  _SessionType('calm_music', 'stress.calm_music', Icons.music_note_outlined),
  _SessionType('herbal_tea', 'stress.herbal_tea', Icons.emoji_food_beverage_outlined),
  _SessionType('journaling', 'stress.journaling', Icons.edit_note),
  _SessionType('quick_walk', 'stress.quick_walk', Icons.directions_walk_outlined),
];

class _Session {
  final String id;
  final String type;
  final int durationMin;
  final int? stressBefore; // 1-5
  final DateTime time;

  _Session({required this.id, required this.type, required this.durationMin, this.stressBefore, required this.time});

  Map<String, dynamic> toJson() => {'id': id, 'type': type, 'durationMin': durationMin, 'stressBefore': stressBefore, 'time': time.toIso8601String()};
  factory _Session.fromJson(Map<String, dynamic> j) => _Session(
        id: j['id'] as String,
        type: j['type'] as String,
        durationMin: (j['durationMin'] as num).toInt(),
        stressBefore: j['stressBefore'] == null ? null : (j['stressBefore'] as num).toInt(),
        time: DateTime.parse(j['time'] as String),
      );
}

class AntiStressHubScreen extends StatefulWidget {
  const AntiStressHubScreen({super.key});

  @override
  State<AntiStressHubScreen> createState() => _AntiStressHubScreenState();
}

class _AntiStressHubScreenState extends State<AntiStressHubScreen> {
  List<_Session> _sessions = [];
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
      _sessions = raw.map(_Session.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _sessions.map((s) => s.toJson()).toList());

  Future<void> _add(String type, int duration, int? stressBefore) async {
    setState(() {
      _sessions.insert(0, _Session(id: DateTime.now().microsecondsSinceEpoch.toString(), type: type, durationMin: duration, stressBefore: stressBefore, time: DateTime.now()));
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
      builder: (_) => _AddSessionSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('stress.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final totalMinutes = _sessions.fold(0, (sum, s) => sum + s.durationMin);

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('stress.title'))),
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
              child: Icon(Icons.self_improvement_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('stress.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                    Text(context.t('stress.sessions'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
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
                    Text(context.t('stress.total_minutes'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('$totalMinutes', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('stress.start_session'))),
        ),
        const SizedBox(height: 22),
        if (_sessions.isNotEmpty) ...[
          Text(context.t('stress.your_progress'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
          const SizedBox(height: 10),
          Column(
            children: [
              for (final s in _sessions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Icon(_kTypes.firstWhere((t) => t.id == s.type, orElse: () => _kTypes.first).icon, size: 16, color: c.brand),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${context.t('stress.${s.type}')} · ${s.durationMin} ${context.t('stress.min')}', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              Text(DateFormat('MMM d, HH:mm').format(s.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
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
      ],
    ),
      ),
    );
  }
}

class _AddSessionSheet extends StatefulWidget {
  final Future<void> Function(String type, int duration, int? stressBefore) onSubmit;
  const _AddSessionSheet({required this.onSubmit});

  @override
  State<_AddSessionSheet> createState() => _AddSessionSheetState();
}

class _AddSessionSheetState extends State<_AddSessionSheet> {
  String _type = 'breathe';
  final _durationController = TextEditingController(text: '5');
  int _stressBefore = 3;

  @override
  void dispose() {
    _durationController.dispose();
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
            Text(context.t('stress.start_session'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            Text(context.t('stress.session_type'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _kTypes)
                  ChoiceChip(
                    label: Text(context.t(t.labelKey)),
                    selected: _type == t.id,
                    onSelected: (_) => setState(() => _type = t.id),
                    selectedColor: c.brand,
                    labelStyle: TextStyle(color: _type == t.id ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.5),
                    backgroundColor: c.bgTertiary,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _durationController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: '${context.t('stress.duration')} (${context.t('stress.min')})'),
            ),
            const SizedBox(height: 14),
            Text(context.t('stress.stress_level_before'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
            const SizedBox(height: 8),
            Row(
              children: List.generate(5, (i) {
                final level = i + 1;
                final selected = _stressBefore == level;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _stressBefore = level),
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? c.brand : c.bgTertiary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('$level', style: TextStyle(color: selected ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w700)),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final duration = int.tryParse(_durationController.text.trim()) ?? 5;
                  await widget.onSubmit(_type, duration, _stressBefore);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('stress.start')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

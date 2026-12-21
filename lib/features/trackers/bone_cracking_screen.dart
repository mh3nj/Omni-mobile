import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_bone_cracking';

class _Incident {
  final String id;
  final int times;
  final String joints;
  final DateTime time;
  _Incident({required this.id, required this.times, this.joints = '', required this.time});

  Map<String, dynamic> toJson() => {'id': id, 'times': times, 'joints': joints, 'time': time.toIso8601String()};
  factory _Incident.fromJson(Map<String, dynamic> j) => _Incident(
        id: j['id'] as String,
        times: (j['times'] as num).toInt(),
        joints: (j['joints'] as String?) ?? '',
        time: DateTime.parse(j['time'] as String),
      );
}

String _dateKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class BoneCrackingScreen extends StatefulWidget {
  const BoneCrackingScreen({super.key});

  @override
  State<BoneCrackingScreen> createState() => _BoneCrackingScreenState();
}

class _BoneCrackingScreenState extends State<BoneCrackingScreen> {
  List<_Incident> _incidents = [];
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
      _incidents = raw.map(_Incident.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _incidents.map((i) => i.toJson()).toList());

  Set<String> get _badDays => _incidents.map((i) => _dateKey(i.time)).toSet();

  int get _currentStreak {
    var streak = 0;
    var cursor = DateTime.now();
    while (!_badDays.contains(_dateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
      if (streak > 3650) break;
    }
    return streak;
  }

  int get _bestStreak {
    if (_incidents.isEmpty) return _currentStreak;
    final sortedDates = _badDays.map((k) => DateTime.parse(k)).toList()..sort();
    var best = 0;
    for (var i = 0; i < sortedDates.length; i++) {
      final gap = i == 0 ? 0 : sortedDates[i].difference(sortedDates[i - 1]).inDays - 1;
      if (gap > best) best = gap;
    }
    final sinceLast = DateTime.now().difference(sortedDates.last).inDays;
    return sinceLast > best ? sinceLast : best;
  }

  Future<void> _logIncident(int times, String joints) async {
    setState(() {
      _incidents.insert(0, _Incident(id: DateTime.now().microsecondsSinceEpoch.toString(), times: times, joints: joints, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _incidents.removeWhere((i) => i.id == id));
    await _persist();
  }

  void _openLogSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LogIncidentSheet(onSubmit: _logIncident),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('smart_tools.bone_cracking'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('smart_tools.bone_cracking'))),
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
              child: Icon(Icons.accessibility_new_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('smart_tools.bone_cracking'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: c.brandGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Icon(Icons.local_fire_department, color: c.brandInk, size: 26),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('common.current_streak'), style: TextStyle(color: c.brandInk.withOpacity(0.9), fontSize: 12.5, fontWeight: FontWeight.w600)),
                  Text('$_currentStreak ${context.t('common.days')}', style: TextStyle(color: c.brandInk, fontSize: 24, fontWeight: FontWeight.w800)),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(context.t('common.best_streak'), style: TextStyle(color: c.brandInk.withOpacity(0.9), fontSize: 11.5, fontWeight: FontWeight.w600)),
                  Text('$_bestStreak', style: TextStyle(color: c.brandInk, fontSize: 18, fontWeight: FontWeight.w800)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(onPressed: _openLogSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('bone_cracking.how_many_times'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('common.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_incidents.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('common.no_entries'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final i in _incidents)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${i.times}× ${i.joints.isNotEmpty ? "· ${i.joints}" : ""}', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                              Text(DateFormat('MMM d, HH:mm').format(i.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(i.id)),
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

class _LogIncidentSheet extends StatefulWidget {
  final Future<void> Function(int times, String joints) onSubmit;
  const _LogIncidentSheet({required this.onSubmit});

  @override
  State<_LogIncidentSheet> createState() => _LogIncidentSheetState();
}

class _LogIncidentSheetState extends State<_LogIncidentSheet> {
  final _timesController = TextEditingController(text: '1');
  final _jointsController = TextEditingController();

  @override
  void dispose() {
    _timesController.dispose();
    _jointsController.dispose();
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
            Text(context.t('bone_cracking.how_many_times'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            TextField(
              controller: _timesController,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: context.t('bone_cracking.how_many_times')),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _jointsController,
              decoration: InputDecoration(labelText: context.t('bone_cracking.which_joints')),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final times = int.tryParse(_timesController.text.trim()) ?? 1;
                  await widget.onSubmit(times, _jointsController.text.trim());
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('common.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

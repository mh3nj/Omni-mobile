import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kLogKey = 'omni_liver_logs';
const _kStreakKey = 'omni_liver_alcohol_free_days';

class _LiverLog {
  final String id;
  final double units;
  final DateTime time;
  final String notes;
  _LiverLog({required this.id, required this.units, required this.time, this.notes = ''});

  Map<String, dynamic> toJson() => {'id': id, 'units': units, 'time': time.toIso8601String(), 'notes': notes};
  factory _LiverLog.fromJson(Map<String, dynamic> j) => _LiverLog(
        id: j['id'] as String,
        units: (j['units'] as num).toDouble(),
        time: DateTime.parse(j['time'] as String),
        notes: (j['notes'] as String?) ?? '',
      );
}

String _dateKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class LiverTrackerScreen extends StatefulWidget {
  const LiverTrackerScreen({super.key});

  @override
  State<LiverTrackerScreen> createState() => _LiverTrackerScreenState();
}

class _LiverTrackerScreenState extends State<LiverTrackerScreen> {
  List<_LiverLog> _logs = [];
  Set<String> _alcoholDays = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kLogKey);
    final rawDays = LocalStore.instance.getString(_kStreakKey);
    setState(() {
      _logs = raw.map(_LiverLog.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      if (rawDays != null && rawDays.isNotEmpty) {
        try {
          _alcoholDays = Set<String>.from((jsonDecode(rawDays) as List).map((e) => e.toString()));
        } catch (_) {}
      }
      _loaded = true;
    });
  }

  Future<void> _persistLogs() => LocalStore.instance.setList(_kLogKey, _logs.map((l) => l.toJson()).toList());
  Future<void> _persistDays() => LocalStore.instance.setString(_kStreakKey, jsonEncode(_alcoholDays.toList()));

  int get _alcoholFreeStreak {
    var streak = 0;
    var cursor = DateTime.now();
    while (!_alcoholDays.contains(_dateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
      if (streak > 3650) break; // safety bound
    }
    return streak;
  }

  Future<void> _addLog(double units, String notes) async {
    setState(() {
      _logs.insert(0, _LiverLog(id: DateTime.now().microsecondsSinceEpoch.toString(), units: units, time: DateTime.now(), notes: notes));
      if (units > 0) _alcoholDays.add(_dateKey(DateTime.now()));
    });
    await _persistLogs();
    await _persistDays();
  }

  Future<void> _delete(String id) async {
    setState(() => _logs.removeWhere((l) => l.id == id));
    await _persistLogs();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddLiverLogSheet(onSubmit: _addLog),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.filter_alt_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('liver.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                  Text(context.t('liver.alcohol_free_streak'), style: TextStyle(color: c.brandInk.withOpacity(0.9), fontSize: 12.5, fontWeight: FontWeight.w600)),
                  Text('$_alcoholFreeStreak ${context.t('common.days')}', style: TextStyle(color: c.brandInk, fontSize: 24, fontWeight: FontWeight.w800)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('liver.add_log'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('liver.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_logs.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('liver.no_entries'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final l in _logs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Icon(l.units > 0 ? Icons.local_bar_outlined : Icons.check_circle_outline, size: 16, color: l.units > 0 ? c.statusWarn : c.statusGood),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l.units > 0 ? '${l.units.toStringAsFixed(1)} ${context.t('liver.units')}' : context.t('liver.alcohol_free_streak'),
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary),
                          ),
                        ),
                        Text(DateFormat('MMM d, HH:mm').format(l.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(l.id)),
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

class _AddLiverLogSheet extends StatefulWidget {
  final Future<void> Function(double units, String notes) onSubmit;
  const _AddLiverLogSheet({required this.onSubmit});

  @override
  State<_AddLiverLogSheet> createState() => _AddLiverLogSheetState();
}

class _AddLiverLogSheetState extends State<_AddLiverLogSheet> {
  final _unitsController = TextEditingController(text: '0');
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _unitsController.dispose();
    _notesController.dispose();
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
            Text(context.t('liver.add_log'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            TextField(
              controller: _unitsController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: '${context.t('liver.alcohol')} (${context.t('liver.units')})'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: InputDecoration(labelText: context.t('liver.notes')),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final units = double.tryParse(_unitsController.text.trim()) ?? 0;
                  await widget.onSubmit(units, _notesController.text.trim());
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('liver.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

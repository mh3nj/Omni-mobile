import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kPills = 'omni_pills';
const _kLogs = 'omni_pill_logs';

class PillTrackerScreen extends StatefulWidget {
  const PillTrackerScreen({super.key});

  @override
  State<PillTrackerScreen> createState() => _PillTrackerScreenState();
}

class _PillTrackerScreenState extends State<PillTrackerScreen> {
  List<Map<String, dynamic>> _pills = [];
  List<Map<String, dynamic>> _logs = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    if (mounted) setState(() { _pills = readList(_kPills); _logs = readList(_kLogs); _loaded = true; });
  }

  Future<void> _persist() async {
    await writeList(_kPills, _pills);
    await writeList(_kLogs, _logs);
  }

  List<String> _times(dynamic v) => v is List ? List<String>.from(v.map((e) => e.toString())) : <String>[];

  bool _activeToday(Map<String, dynamic> p) {
    if (p['active'] == false) return false;
    final today = todayYmd();
    final start = (p['startDate'] ?? '').toString();
    final end = (p['endDate'] ?? '').toString();
    if (start.isNotEmpty && start.compareTo(today) > 0) return false;
    if (end.isNotEmpty && end.compareTo(today) < 0) return false;
    if (p['frequency'] == 'weekly' && start.isNotEmpty) {
      final s = DateTime.tryParse(start);
      if (s != null && s.weekday != DateTime.now().weekday) return false;
    }
    return true;
  }

  Future<void> _openPillForm({Map<String, dynamic>? edit}) async {
    final res = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PillFormSheet(initial: edit ?? const {}),
    );
    if (res == null) return;
    final entry = {...res, 'id': edit?['id'] ?? newId()};
    setState(() {
      if (edit != null) {
        final i = _pills.indexWhere((p) => p['id'] == edit['id']);
        if (i >= 0) _pills[i] = entry; else _pills.insert(0, entry);
      } else {
        _pills.insert(0, entry);
      }
    });
    await _persist();
  }

  Future<void> _deletePill(Map<String, dynamic> p) async {
    if (!await confirmDelete(context, 'pill.delete_confirm')) return;
    setState(() {
      _pills.removeWhere((x) => x['id'] == p['id']);
      _logs.removeWhere((l) => l['pillId'] == p['id']);
    });
    await _persist();
  }

  Future<void> _toggleActive(Map<String, dynamic> p) async {
    setState(() {
      final i = _pills.indexWhere((x) => x['id'] == p['id']);
      if (i >= 0) _pills[i] = {..._pills[i], 'active': _pills[i]['active'] == false};
    });
    await _persist();
  }

  Map<String, dynamic>? _logFor(String pillId, String time) {
    for (final l in _logs) {
      if (l['pillId'] == pillId && l['scheduledTime'] == time && l['date'] == todayYmd()) return l;
    }
    return null;
  }

  Future<void> _setLogStatus(Map<String, dynamic> pill, String time, String status) async {
    final existing = _logFor(pill['id'].toString(), time);
    final log = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'pillId': pill['id'],
      'scheduledTime': time,
      'date': todayYmd(),
      'status': status,
      if (status == 'taken') 'takenTime': hhmm(DateTime.now()),
    };
    setState(() {
      _logs.removeWhere((l) => l['id'] == log['id']);
      _logs.insert(0, log);
    });
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final due = <Map<String, dynamic>>[];
    for (final p in _pills.where((p) => _activeToday(p) && p['taken'] != true)) {
      for (final t in (_times(p['times']).isEmpty ? ['08:00'] : _times(p['times']))) {
        due.add({'pill': p, 'time': t});
      }
    }
    final takenCount = due.where((d) => _logFor(d['pill']['id'].toString(), d['time'])?['status'] == 'taken').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'pill.title', icon: Icons.medication_outlined),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _openPillForm(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('pill.add')))),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('pill.today_due'), value: '${due.length}'),
          parityStat(context, label: context.t('pill.taken'), value: '$takenCount / ${due.length}'),
          parityStat(context, label: context.t('pill.all_medications'), value: '${_pills.length}'),
          parityStat(context, label: context.t('pill.today_schedule'), value: '${due.length - takenCount}'),
        ]),
        const SizedBox(height: 16),
        Text(context.t('pill.today_due'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (due.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 18), child: Center(child: Text(context.t('pill.none_due'), style: TextStyle(color: c.textMuted))))
        else
          for (final d in due)
            Builder(builder: (ctx) {
              final p = d['pill'] as Map<String, dynamic>;
              final time = d['time'].toString();
              final log = _logFor(p['id'].toString(), time);
              final status = log?['status']?.toString();
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OmniCardShell(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('${p['name']}${(p['dosage'] ?? '').toString().isNotEmpty ? ' · ${p['dosage']}' : ''} · $time', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary))),
                          if (status != null) Text(context.t('pill.$status'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: status == 'taken' ? c.statusGood : (status == 'missed' ? c.statusBad : c.statusWarn))),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ActionChip(avatar: const Icon(Icons.check, size: 14), label: Text(context.t('pill.taken')), onPressed: () => _setLogStatus(p, time, 'taken')),
                          ActionChip(avatar: const Icon(Icons.close, size: 14), label: Text(context.t('pill.missed')), onPressed: () => _setLogStatus(p, time, 'missed')),
                          ActionChip(avatar: const Icon(Icons.snooze, size: 14), label: Text(context.t('pill.snoozed')), onPressed: () => _setLogStatus(p, time, 'snoozed')),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        const SizedBox(height: 16),
        Text('${context.t('pill.all_medications')} (${_pills.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_pills.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('pill.no_medications'), style: TextStyle(color: c.textMuted))))
        else
          for (final p in _pills)
            OmniCardShell(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${p['name']}${(p['dosage'] ?? '').toString().isNotEmpty ? ' · ${p['dosage']}' : ''}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                        Text('${context.t('pill.${p['frequency'] ?? 'daily'}')} · ${_times(p['times']).join(', ')} · ${context.t('pill.start_date')}: ${p['startDate'] ?? ''}${(p['endDate'] ?? '').toString().isNotEmpty ? ' → ${p['endDate']}' : ''}${p['active'] == false ? ' · ${context.t('pill.deactivate')}' : ''}', style: TextStyle(fontSize: 11.5, color: c.textSecondary)),
                        if ((p['notes'] ?? '').toString().isNotEmpty) Text(p['notes'].toString(), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                      ],
                    ),
                  ),
                  TextButton(onPressed: () => _toggleActive(p), child: Text(context.t(p['active'] == false ? 'pill.activate' : 'pill.deactivate'), style: const TextStyle(fontSize: 12))),
                  IconButton(icon: Icon(Icons.edit_outlined, size: 16, color: c.textMuted), onPressed: () => _openPillForm(edit: p)),
                  IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _deletePill(p)),
                ],
              ),
            ),
        const SizedBox(height: 16),
        Text('${context.t('pill.taken')} · ${context.t('common.history')}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_logs.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(context.t('common.no_entries'), style: TextStyle(color: c.textMuted)))
        else
          for (final l in _logs.take(20))
            Builder(builder: (ctx) {
              final p = _pills.where((p) => p['id'] == l['pillId']).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
              return parityLogRow(
                ctx,
                title: '${p?['name'] ?? ''} · ${l['scheduledTime'] ?? ''} · ${ctx.t('pill.${l['status'] ?? 'taken'}')}',
                subtitle: '${fmtDateShort(ctx, (l['date'] ?? '').toString())}${l['takenTime'] != null ? ' · ${l['takenTime']}' : ''}',
              );
            }),
      ],
    );
  }
}

class OmniCardShell extends StatelessWidget {
  final Widget child;
  const OmniCardShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
      child: child,
    );
  }
}

class _PillFormSheet extends StatefulWidget {
  final Map<String, dynamic> initial;
  const _PillFormSheet({required this.initial});

  @override
  State<_PillFormSheet> createState() => _PillFormSheetState();
}

class _PillFormSheetState extends State<_PillFormSheet> {
  late final TextEditingController _name;
  late final TextEditingController _dosage;
  late final TextEditingController _notes;
  String _frequency = 'daily';
  String _startDate = todayYmd();
  String _endDate = '';
  List<String> _times = ['08:00'];

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    _name = TextEditingController(text: (i['name'] ?? '').toString());
    _dosage = TextEditingController(text: (i['dosage'] ?? '').toString());
    _notes = TextEditingController(text: (i['notes'] ?? '').toString());
    _frequency = (i['frequency'] ?? 'daily').toString();
    _startDate = (i['startDate'] ?? todayYmd()).toString();
    _endDate = (i['endDate'] ?? '').toString();
    if (i['times'] is List && (i['times'] as List).isNotEmpty) {
      _times = List<String>.from((i['times'] as List).map((e) => e.toString()));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool end) async {
    final cur = DateTime.tryParse(end ? _endDate : _startDate) ?? DateTime.now();
    final p = await showDatePicker(context: context, initialDate: cur, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (p != null) setState(() => end ? _endDate = ymd(p) : _startDate = ymd(p));
  }

  Future<void> _addTime() async {
    final p = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 8, minute: 0));
    if (p != null) {
      final t = '${p.hour.toString().padLeft(2, '0')}:${p.minute.toString().padLeft(2, '0')}';
      if (!_times.contains(t)) setState(() => _times.add(t));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final edit = widget.initial.isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t(edit ? 'pill.edit' : 'pill.add'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 12),
              TextField(controller: _name, decoration: InputDecoration(labelText: context.t('pill.name'), hintText: context.t('pill.name_placeholder'))),
              const SizedBox(height: 10),
              TextField(controller: _dosage, decoration: InputDecoration(labelText: context.t('pill.dosage'), hintText: context.t('pill.dosage_placeholder'))),
              const SizedBox(height: 10),
              Text(context.t('pill.frequency'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, children: [
                for (final f in ['daily', 'multiple', 'weekly'])
                  ChoiceChip(label: Text(context.t('pill.$f')), selected: _frequency == f, onSelected: (_) => setState(() => _frequency = f)),
              ]),
              const SizedBox(height: 10),
              Text(context.t('pill.times'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (var i = 0; i < _times.length; i++)
                  InputChip(label: Text(_times[i]), onDeleted: _times.length > 1 ? () => setState(() => _times.removeAt(i)) : null),
                ActionChip(avatar: const Icon(Icons.add, size: 14), label: Text(context.t('pill.add_time')), onPressed: _addTime),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => _pickDate(false), child: Text('${context.t('pill.start_date')}: $_startDate'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: () => _pickDate(true), child: Text('${context.t('pill.end_date')}: ${_endDate.isEmpty ? '—' : _endDate}'))),
              ]),
              const SizedBox(height: 10),
              TextField(controller: _notes, decoration: InputDecoration(labelText: context.t('common.notes'), hintText: context.t('pill.notes_placeholder'))),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (_name.text.trim().isEmpty) return;
                    Navigator.of(context).pop({
                      'name': _name.text.trim(),
                      'dosage': _dosage.text.trim(),
                      'frequency': _frequency,
                      'times': _times,
                      'startDate': _startDate,
                      if (_endDate.isNotEmpty) 'endDate': _endDate,
                      'notes': _notes.text.trim(),
                      'active': widget.initial['active'] ?? true,
                    });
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

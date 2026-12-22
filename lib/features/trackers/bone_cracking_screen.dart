import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_bone_cracking';

class BoneCrackingScreen extends StatefulWidget {
  const BoneCrackingScreen({super.key});

  @override
  State<BoneCrackingScreen> createState() => _BoneCrackingScreenState();
}

class _BoneCrackingScreenState extends State<BoneCrackingScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _loaded = false;
  String _date = todayYmd();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    raw.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    if (mounted) setState(() { _entries = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _entries);

  List<FieldDef> _fields() => [
        const FieldDef('date', FieldKind.date, labelKey: 'common.date'),
        const FieldDef('noCracking', FieldKind.toggle, labelKey: 'bone_cracking.no_cracking_today'),
        const FieldDef('timesCracked', FieldKind.integer, labelKey: 'bone_cracking.how_many_times', visibleWhen: _cracked),
        FieldDef('jointsCracked', FieldKind.multiChoice, labelKey: 'bone_cracking.which_joints', storeLabel: true, visibleWhen: _cracked, options: prefixOptions('bone_cracking.joints_list', ['fingers', 'wrists', 'knees', 'ankles', 'neck', 'back', 'toes'])),
        const FieldDef('notes', FieldKind.text, labelKey: 'common.notes'),
      ];

  static bool _cracked(Map<String, dynamic> v) => v['noCracking'] != true;

  Future<void> _openForm({Map<String, dynamic>? edit}) async {
    Map<String, dynamic>? existing = edit;
    if (existing == null) {
      for (final e in _entries) {
        if (e['date'] == _date) { existing = e; break; }
      }
    }
    final initial = {
      'date': _date,
      'noCracking': true,
      'timesCracked': null,
      'jointsCracked': <String>[],
      if (existing != null) ...existing,
    };
    final res = await showParityForm(context, titleKey: existing != null ? 'common.edit' : 'common.log_today', fields: _fields(), initial: initial, saveKey: 'common.save');
    if (res == null) return;
    final no = res['noCracking'] == true;
    final entry = <String, dynamic>{
      'id': existing?['id'] ?? newId(),
      'date': res['date'] ?? _date,
      'noCracking': no,
      if (!no && res['timesCracked'] != null) 'timesCracked': res['timesCracked'],
      if (!no && ((res['jointsCracked'] as List?) ?? const []).isNotEmpty) 'jointsCracked': res['jointsCracked'],
      if ((res['notes'] ?? '').toString().isNotEmpty) 'notes': res['notes'],
    };
    setState(() {
      _entries.removeWhere((e) => e['id'] == entry['id'] || e['date'] == entry['date']);
      _entries.insert(0, entry);
      _entries.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
      _date = entry['date'].toString();
    });
    await _persist();
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    if (!await confirmDelete(context, 'common.delete')) return;
    setState(() => _entries.removeWhere((x) => x['id'] == e['id']));
    await _persist();
  }

  int get _currentStreak {
    if (_entries.isEmpty || _entries.first['noCracking'] != true) return 0;
    var s = 0;
    DateTime? prev;
    for (final e in _entries) {
      if (e['noCracking'] != true) break;
      final d = DateTime.tryParse((e['date'] ?? '').toString());
      if (d == null) break;
      if (prev != null && prev.difference(d).inDays != 1) break;
      s++;
      prev = d;
    }
    return s;
  }

  int get _bestStreak {
    var best = 0;
    var cur = 0;
    DateTime? prev;
    final sorted = [..._entries]..sort((a, b) => (a['date'] ?? '').toString().compareTo((b['date'] ?? '').toString()));
    for (final e in sorted) {
      if (e['noCracking'] != true) { cur = 0; prev = null; continue; }
      final d = DateTime.tryParse((e['date'] ?? '').toString());
      if (d == null) continue;
      if (prev != null && d.difference(prev).inDays == 1) { cur++; } else { cur = 1; }
      if (cur > best) best = cur;
      prev = d;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final successes = _entries.where((e) => e['noCracking'] == true).length;
    final rate = _entries.isEmpty ? 0 : (successes * 100 / _entries.length).round();
    final today = _entries.where((e) => e['date'] == _date).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'smart_tools.bone_cracking', icon: Icons.accessibility_new_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('common.current_streak'), value: '$_currentStreak ${context.t('habits.days_tracked') == context.t('habits.days_tracked') ? context.t('common.days') : ''}'),
          parityStat(context, label: context.t('habits.days_tracked'), value: '${_entries.length}'),
          parityStat(context, label: context.t('common.success_rate'), value: '$rate%'),
          parityStat(context, label: context.t('common.best_streak'), value: '$_bestStreak ${context.t('common.days')}'),
        ]),
        const SizedBox(height: 12),
        if (today != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: (today['noCracking'] == true ? c.statusGood : c.statusWarn).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Text(today['noCracking'] == true ? context.t('bone_cracking.success_message') : context.t('bone_cracking.failure_message'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: today['noCracking'] == true ? c.statusGood : c.statusWarn)),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_date) ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _date = ymd(p));
            }, icon: const Icon(Icons.calendar_today_outlined, size: 15), label: Text(fmtDateShort(context, _date)))),
            const SizedBox(width: 8),
            Expanded(child: ElevatedButton.icon(onPressed: () => _openForm(), icon: const Icon(Icons.add, size: 17), label: Text(context.t('common.log_today'), overflow: TextOverflow.ellipsis))),
          ],
        ),
        const SizedBox(height: 14),
        Text('${context.t('common.history')} (${_entries.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('common.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final e in _entries)
            parityLogRow(
              context,
              title: '${fmtDateShort(context, (e['date'] ?? '').toString())} · ${e['noCracking'] == true ? context.t('bone_cracking.no_cracking') : '${e['timesCracked'] ?? 0} ${context.t('common.times')}'}',
              subtitle: '${((e['jointsCracked'] as List?) ?? const []).isNotEmpty ? '${context.t('bone_cracking.joints')}: ${(e['jointsCracked'] as List).join(', ')}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
              onEdit: () => _openForm(edit: e),
              onDelete: () => _delete(e),
            ),
        parityTip(context, 'bone_cracking'),
      ],
    );
  }
}
